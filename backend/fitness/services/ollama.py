import os
import json
import requests
from typing import Optional, Dict, Any

OLLAMA_HOST = os.getenv("OLLAMA_HOST", "http://localhost:11434")
OLLAMA_MODEL = os.getenv("OLLAMA_MODEL", "qwen3.5:latest")


def _local_post(url, **kwargs):
    from urllib.parse import urlsplit
    endpoint = urlsplit(url)
    if endpoint.scheme not in ('http', 'https') or endpoint.hostname not in ('127.0.0.1', 'localhost', '::1') or endpoint.username is not None:
        raise ValueError('Only local inference is enabled.')
    with requests.Session() as session:
        session.trust_env = False
        return session.post(url, allow_redirects=False, **kwargs)


def call_ollama(prompt: str) -> Dict[str, Any]:
    """
    Call local Ollama for AI reasoning.
    Returns dict with 'response' and 'error' fields.
    """
    try:
        response = _local_post(
            f"{OLLAMA_HOST}/api/generate",
            json={
                "model": OLLAMA_MODEL,
                "prompt": prompt,
                "stream": False,
                "think": False,
                "format": "json"
            },
            timeout=30
        )

        if response.status_code == 200:
            data = response.json()
            return {
                "response": data.get("response", ""),
                "error": None
            }
        else:
            return {
                "response": "",
                "error": f"HTTP {response.status_code}: {response.text}"
            }
    except requests.exceptions.ConnectionError:
        return {
            "response": "",
            "error": "Ollama connection refused - is it running?"
        }
    except requests.exceptions.Timeout:
        return {
            "response": "",
            "error": "Ollama request timed out"
        }
    except Exception as e:
        return {
            "response": "",
            "error": str(e)
        }



def call_ollama_text(prompt: str, timeout: int = 60) -> Dict[str, Any]:
    """Call local Ollama for conversational text output. No paid OpenAI APIs."""
    try:
        response = _local_post(
            f"{OLLAMA_HOST}/api/generate",
            json={
                "model": OLLAMA_MODEL,
                "prompt": prompt,
                "stream": False,
                "think": False,
                "options": {
                    "temperature": 0.25,
                    "top_p": 0.85,
                    "num_ctx": 4096,
                    "num_predict": 220,
                },
            },
            timeout=timeout,
        )

        if response.status_code == 200:
            data = response.json()
            return {
                "response": data.get("response", "").strip(),
                "error": None,
                "model": OLLAMA_MODEL,
            }

        return {
            "response": "",
            "error": f"HTTP {response.status_code}: {response.text}",
            "model": OLLAMA_MODEL,
        }
    except requests.exceptions.ConnectionError:
        return {
            "response": "",
            "error": "Ollama connection refused - is it running?",
            "model": OLLAMA_MODEL,
        }
    except requests.exceptions.Timeout:
        return {
            "response": "",
            "error": "Ollama request timed out",
            "model": OLLAMA_MODEL,
        }
    except Exception as e:
        return {
            "response": "",
            "error": str(e),
            "model": OLLAMA_MODEL,
        }

def call_ollama_recovery_analysis(
    workout_name: str,
    duration_minutes: int,
    intensity: float,
    recent_workload: float,
    sleep_quality: float,
    hrv_trend_score: Optional[float] = None
) -> Dict[str, Any]:
    """
    Call Ollama to analyze recovery and generate personalized recommendation.
    Falls back to rule-based logic if Ollama is unavailable.
    """
    prompt = f"""Analyze this workout completion for recovery:
- Workout: {workout_name}, {duration_minutes} min, intensity {intensity}
- Recent workload (last 7 days): {recent_workload} workload points
- Sleep quality: {sleep_quality} hours avg
- HRV trend: {hrv_trend_score or 'N/A'}

Provide JSON response:
{{
  "recovery_score": <number 0-100>,
  "recommendation": "<rest_day|light_mobility|normal_training|increase_intensity>",
  "reasoning": "<brief explanation>",
  "tips": ["<tip1>", "<tip2>"]
}}
"""

    result = call_ollama(prompt)

    if result["error"] is None and result["response"]:
        try:
            analysis = json.loads(result["response"])
            return analysis
        except json.JSONDecodeError:
            pass

    # Fallback to rule-based logic if Ollama unavailable
    recent_volume = min(recent_workload, 100)
    sleep_score = sleep_quality / 8.0
    hrv_score = hrv_trend_score or 70

    score = (100 - recent_volume * 0.3) + (sleep_score * 40) + (hrv_score * 30)
    score = max(0, min(100, score))

    if score < 40:
        action = "rest_day"
        reasoning = "High recent workload and/or poor sleep - prioritize recovery"
    elif score < 60:
        action = "light_mobility"
        reasoning = "Moderate recovery - light active recovery recommended"
    elif score < 80:
        action = "normal_training"
        reasoning = "Good recovery - can proceed with normal training"
    else:
        action = "increase_intensity"
        reasoning = "Excellent recovery - consider progressive overload"

    return {
        "recovery_score": round(score, 1),
        "recommendation": action,
        "reasoning": reasoning,
        "tips": ["Stay hydrated", "Get 7-9 hours sleep", "Light stretching"]
    }


def call_ollama_nutrition_targets(
    username: str,
    goal: str,
    height_inches: float,
    weight_kg: float,
    age: int,
    gender: str,
    workout_burn: int,
    last_week_weights: list,
    preferences: Optional[str] = None,
    disliked_foods: Optional[str] = None
) -> Dict[str, Any]:
    """
    Calculate personalized nutrition targets using Ollama for personalized adjustments.
    Falls back to standard formulas if Ollama unavailable.
    """
    bmr = 10 * weight_kg + 6.25 * (height_inches * 2.54) * (1 if gender == 'male' else 0) - 5 * age + (5 if gender == 'male' else -160)
    tdee = bmr + workout_burn

    prompt = f"""Calculate personalized nutrition targets:
- User: {username}, goal: {goal}
- BMR: {bmr:.1f}
- Workout burn: {workout_burn} cal
- Last 7 days weight: {', '.join(str(w) for w in last_week_weights)} kg
- Dietary preferences: {preferences or 'none'}
- Disliked foods: {disliked_foods or 'none'}

Provide JSON response:
{{
  "target_calories": <number>,
  "protein_grams": <number>,
  "carbs_grams": <number>,
  "fat_grams": <number>,
  "meal_slots": ["<meal1>", "<meal2>", "<snack1>", "<snack2>"],
  "reasoning": "<explanation>"
}}
"""

    result = call_ollama(prompt)

    if result["error"] is None and result["response"]:
        try:
            budget = json.loads(result["response"])
            return budget
        except json.JSONDecodeError:
            pass

    # Fallback to standard formulas
    if goal == "lose_weight":
        target_calories = tdee * 0.8
    elif goal == "gain_muscle":
        target_calories = tdee * 1.1
    else:
        target_calories = tdee

    protein_grams = target_calories * 0.3 / 4
    carbs_grams = target_calories * 0.45 / 4
    fat_grams = target_calories * 0.25 / 9

    return {
        "target_calories": int(target_calories),
        "protein_grams": int(protein_grams),
        "carbs_grams": int(carbs_grams),
        "fat_grams": int(fat_grams),
        "meal_slots": ["breakfast", "lunch", "dinner", "snack"],
        "reasoning": f"BMR: {bmr:.1f} kcal, TDEE: {tdee:.1f} kcal"
    }


def call_ollama_recipe_recommendations(
    goal: str,
    available_ingredients: list,
    budget_per_meal: float,
    restrictions: Optional[str] = None,
    preferred_cuisines: Optional[str] = None,
    disliked_ingredients: Optional[str] = None
) -> list:
    """
    Recommend recipes using Ollama for personalized suggestions based on preferences.
    Falls back to database lookup if Ollama unavailable.
    """
    prompt = f"""Recommend recipes for:
- User goal: {goal}
- Available ingredients: {', '.join(available_ingredients)}
- Budget per meal: ${budget_per_meal:.2f}
- Dietary restrictions: {restrictions or 'none'}
- Preferred cuisines: {preferred_cuisines or 'none'}
- Disliked ingredients: {disliked_ingredients or 'none'}

Return top 5 recipe suggestions in JSON:
[
  {{
    "name": "<recipe name>",
    "calories": <number>,
    "protein": <number>,
    "carbs": <number>,
    "fat": <number>,
    "ingredients": ["<ing1>", "<ing2>"],
    "instructions": "<brief steps>",
    "cuisine": "<type>"
  }},
  ...
]
"""

    result = call_ollama(prompt)

    if result["error"] is None and result["response"]:
        try:
            recipes = json.loads(result["response"])
            return recipes[:5] if isinstance(recipes, list) else []
        except json.JSONDecodeError:
            pass

    # Fallback: return placeholder recipes from database
    return [
        {
            "name": "Grilled Chicken Salad",
            "calories": 350,
            "protein": 35,
            "carbs": 10,
            "fat": 15,
            "ingredients": ["chicken breast", "lettuce", "olive oil", "lemon"],
            "instructions": "Grill chicken, toss with greens and dressing",
            "cuisine": "Mediterranean"
        },
        {
            "name": "Quinoa Bowl",
            "calories": 400,
            "protein": 12,
            "carbs": 60,
            "fat": 10,
            "ingredients": ["quinoa", "vegetables", "tahini"],
            "instructions": "Cook quinoa, add roasted vegetables and tahini dressing",
            "cuisine": "Middle Eastern"
        }
    ]


def call_ollama_insights(
    workouts_by_day: Dict[str, int],
    exercise_totals: Dict[str, float],
    recent_workouts_count: int,
    period_days: int = 7
) -> list:
    """
    Generate actionable insights from workout data using Ollama.
    Falls back to rule-based analysis if Ollama unavailable.
    """
    prompt = f"""Analyze fitness data and provide insights:
- Best days by intensity: {dict(sorted(workouts_by_day.items(), key=lambda x: x[1], reverse=True)[:2])}
- Exercise effectiveness: {dict(sorted(exercise_totals.items(), key=lambda x: x[1], reverse=True)[:3])}
- Recent workouts: {recent_workouts_count} in last {period_days} days

Generate 3-5 actionable insights in JSON:
[
  {{
    "title": "<insight title>",
    "message": "<actionable message>",
    "chart_data": [...],
    "actionable": "<specific recommendation>"
  }},
  ...
]
"""

    result = call_ollama(prompt)

    if result["error"] is None and result["response"]:
        try:
            insights = json.loads(result["response"])
            return insights if isinstance(insights, list) else []
        except json.JSONDecodeError:
            pass

    # Fallback to rule-based insights
    insights = []

    best_days = sorted(workouts_by_day.items(), key=lambda x: x[1], reverse=True)[:2]
    if best_days:
        days = [d[0] for d in best_days]
        insights.append({
            "title": "Peak Performance Days",
            "message": f"You're strongest on {', '.join(days)}",
            "chart_data": [{"day": d[0], "intensity": d[1]} for d in best_days],
            "actionable": "Schedule heavy compounds on these days"
        })

    effective_exercises = sorted(exercise_totals.items(), key=lambda x: x[1], reverse=True)[:3]
    if effective_exercises:
        insights.append({
            "title": "Most Effective Exercises",
            "message": "Focus on these for maximum gains",
            "chart_data": [{"name": e.split('+')[0], "effectiveness": e.split('+')[1]} for e in effective_exercises[:3]],
            "actionable": "Prioritize these exercises in future sessions"
        })

    return insights
