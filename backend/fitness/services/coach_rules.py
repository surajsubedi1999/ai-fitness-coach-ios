"""Server-side Coach answers that must not depend on generated arithmetic."""
import re
from datetime import timedelta

from django.utils import timezone

from ..models import Workout

ENGINE = 'RepSprout planner'
MOVES = ('Comfortable squats', 'Wall push-ups', 'Standing calf raises', 'Standing hip hinges')
DURATION = re.compile(r'\b(\d+|five|ten|fifteen|twenty|thirty)\s*[-–]?\s*(?:m|min(?:ute)?s?)\b')
WORDS = {'five': 5, 'ten': 10, 'fifteen': 15, 'twenty': 20, 'thirty': 30}


def timed_plan(minutes, moves, easy):
    # A whole minute per slot, including transition/rest after the last move.
    work = 20 if easy else 30
    slots = minutes - 2
    rounds, extra = divmod(slots, len(moves))
    if not rounds:
        moves = moves[:slots]
        rounds, extra = 1, 0
    order = ' → '.join(moves)
    ending = f' Then finish with {" → ".join(moves[:extra])}.' if extra else ''
    return (f'{minutes} minutes • Quiet, no equipment\n'
            'Warm up for 1 minute with gentle shoulder rolls and easy weight shifts.\n'
            f'{slots} minutes: {work}s moving, {60-work}s resting each minute, including the last.\n'
            f'{rounds} {"round" if rounds == 1 else "rounds"}: {order}.{ending}\n'
            'Cool down for 1 minute with slow breathing. Rest instead of any move that feels uncomfortable.')


def rule_reply(user, message, previous):
    text = message.casefold()
    if re.search(r'\b(how many|count|total)\b', text) and re.search(r'\b(workouts?|sessions?)\b', text):
        workouts = Workout.objects.filter(user=user)
        today = timezone.localdate()
        if 'this week' in text:
            start = today - timedelta(days=today.weekday())
            count = workouts.filter(date__date__range=(start, today)).count()
            scope = f'this week ({start} to {today}, server dates)'
        elif 'today' in text:
            count = workouts.filter(date__date=today).count()
            scope = 'today (server date)'
        elif re.search(r'week|month|year|since|last|yesterday|days|should|aim|need|can i', text):
            return 'I can count all logged workouts, today’s, or this week’s. Which would you like?', {}
        else:
            count, scope = workouts.count(), 'in total'
        return f'You’ve logged {count} {"workout" if count == 1 else "workouts"} {scope} in this account.', {}

    if re.search(r'\b(progress(ion)?|increase|add more|heavier|more reps|level up)\b', text):
        recent = list(Workout.objects.filter(user=user, date__lte=timezone.now()).order_by('-date')[:2])
        if len(recent) < 2:
            return 'There aren’t two logged sessions to compare yet. Repeat a comfortable routine before adding difficulty.', {}
        last, before = recent
        return (f'Your last two logged sessions lasted {before.duration_minutes} and {last.duration_minutes} minutes, oldest first. '
                'Duration alone can’t tell me whether to increase weight. Compare the same exercise in Progress and keep the load comfortable.', {})

    duration = DURATION.findall(text)
    follow_up = previous and re.search(r'quiet|easier|shorter|instead|swap|replace|avoid|no |skip|low impact|make it', text)
    planning = re.search(r'\b(workout|routine|circuit|training plan|work out|train today|exercise plan)\b', text)
    if not (duration or follow_up or planning or 'what should i train' in text):
        return None, {}
    if not duration and not follow_up and re.search(r'\b(why|logged|history|last|yesterday|explain|nervous|anxious|missed|guilty|scared|motivation)\b', text):
        return None, {}
    if len(duration) > 1 or re.search(r'\d\s*(?:[-–.]|to)\s*\d|\bhours?\b|\bseconds?\b', text):
        return 'Choose one whole-minute workout length from 5 to 30 minutes, including rests.', {}
    if duration:
        value = duration[0]
        minutes = WORDS.get(value) or (int(value) if len(value) <= 2 else 0)
    else:
        minutes = previous.get('minutes')
    if not minutes or not 5 <= minutes <= 30 or ('shorter' in text and not duration):
        return 'How much time do you have? Pick 5–30 minutes, including breaks.', {}

    excluded = set(previous.get('excluded', []))
    restriction = re.search(r"\b(avoid|skip|without|no|swap|replace|exclude|can't do|cannot do)\b", text)
    if restriction:
        limits = text[restriction.end():]
        for pattern, move in zip(('squat', r'push[ -]?up', 'calf|calves', 'hinge'), MOVES):
            if re.search(pattern, limits):
                excluded.add(move)
    if restriction and not re.search(
            r'squat|push[ -]?up|calf|calves|hinge|jump|equipment|weights?|noise|impact', limits):
        return 'I’m not sure which movement to leave out. Name squats, wall push-ups, calf raises or hip hinges.', {}
    moves = [move for move in MOVES if move not in excluded]
    if len(moves) < 2:
        return 'Too few compatible movements for this circuit. Try a different routine in Today.', {}
    easy = bool(previous.get('easy') or re.search(r'beginner|easy|easier|low energy|tired', text))
    state = {'minutes': minutes, 'easy': easy, 'excluded': sorted(excluded)}
    return timed_plan(minutes, moves, easy), state
