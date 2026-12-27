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


def _completed_text(response):
    data = response.json()
    text = data.get('response')
    if (data.get('done') is not True or data.get('done_reason') not in (None, 'stop')
            or data.get('error') or not isinstance(text, str) or not text.strip()):
        raise ValueError('No complete local response')
    return text.strip()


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
            return {
                "response": _completed_text(response),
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



def call_ollama_text(prompt: str, timeout: int = 20, *, system: str = '') -> Dict[str, Any]:
    """Call local Ollama for conversational text output. No paid OpenAI APIs."""
    try:
        response = _local_post(
            f"{OLLAMA_HOST}/api/generate",
            json={
                "model": OLLAMA_MODEL,
                "prompt": prompt,
                "stream": False,
                "think": False,
                "system": system,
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
            return {
                "response": _completed_text(response),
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
    Returns no score if Ollama is unavailable.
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
            if (isinstance(analysis, dict) and type(analysis.get('recovery_score')) in (int, float)
                    and 0 <= analysis['recovery_score'] <= 100
                    and analysis.get('recommendation') in ('rest_day', 'light_mobility', 'normal_training')):
                return analysis
        except json.JSONDecodeError:
            pass
    return {}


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
    Return no targets if inputs or local inference are unavailable.
    """
    if gender not in ('male', 'female') or not all((height_inches, weight_kg, age)):
        return {}
    bmr = 10 * float(weight_kg) + 6.25 * float(height_inches) * 2.54 - 5 * int(age) + (5 if gender == 'male' else -161)

    prompt = f"""Calculate personalized nutrition targets:
- Goal: {goal}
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
            keys = ('target_calories', 'protein_grams', 'carbs_grams', 'fat_grams')
            if isinstance(budget, dict) and all(type(budget.get(k)) is int and budget[k] > 0 for k in keys):
                return budget
        except json.JSONDecodeError:
            pass
    return {}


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
    Returns no recipes if Ollama is unavailable.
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

    # No vetted catalog is available to enforce restrictions during outages.
    return []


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
            "chart_data": [{"name": name, "effectiveness": value} for name, value in effective_exercises],
            "actionable": "Prioritize these exercises in future sessions"
        })

    return insights
