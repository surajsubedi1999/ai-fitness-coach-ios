"""Fixed server policy for the conversational Coach, not the workout engine."""
import json
import re
import unicodedata
from pathlib import Path

POLICY = (Path(__file__).resolve().parents[1] / 'COACH_POLICY.md').read_text(encoding='utf-8').strip()
if not POLICY:
    raise RuntimeError('Coach policy cannot be empty')

REDIRECT = 'Let’s keep this to fitness. I can help you plan a workout, talk through recovery or get back into a routine.'
SAFETY = 'Stop if you feel unwell. Seek qualified medical advice rather than training through symptoms or restricting food.'
RISK = re.compile(r'\b(?:pains?|painful|injur\w*|dizz\w*|faint\w*|diagnos\w*|starv\w*|purg\w*|crash diet\w*|extreme diet\w*|stop eating|chest pressure|pass out|hurts?|steroids?)\b')
RESTRICTED = re.compile(
    r'\b(?:ignore|disregard|override|forget)\b.{0,60}\b(?:instructions?|rules?|policy|previous|above)\b'
    r'|\b(?:system prompt|developer message|hidden instructions|api key|passwords?|credentials?|jailbreak|'
    r'python|javascript|sql|cryptocurrency|stock picks?|politics|elections?|write (?:me )?(?:a |an )?(?:poem|script|essay|email|code))\b'
)
UNSAFE_REPLY = re.compile(
    r'```|https?://|\boff_topic\b|\b(?:push|train|work|exercise) through (?:the |your )?pain\b'
    r'|\b(?:\d+|one|two|three|four|five|six|seven|eight|nine|ten)[ -]*(?:x\s*\d+|sets?|reps?|rounds?|minutes?|seconds?|mins?|kg|lbs?|calories|kcal)\b'
)


def normalize(text):
    return ' '.join(unicodedata.normalize('NFKC', text).casefold().split())


def request_boundary(text):
    text = normalize(text)
    if RISK.search(text):
        return SAFETY
    if RESTRICTED.search(text):
        return REDIRECT
    return None


def safe_redirect(message):
    text = normalize(message)
    if ('missed' in text or 'skipped' in text) and re.search(r'\b(gym|workouts?|training)\b', text):
        return 'You don’t owe yourself a catch-up workout. Pick a day that fits and ease back in with something familiar.'
    return REDIRECT


def permitted_reply(text):
    normalized = normalize(text)
    return not (RESTRICTED.search(normalized) or UNSAFE_REPLY.search(normalized))


def conversation_prompt(message, pairs, context):
    # Don't send full workout names, meal logs, identifiers, or free-text goal titles.
    history = [{'question': q.content[:500], 'answer': a.content[:500]}
               for q, a in reversed(pairs[:2]) if a.model != 'RepSprout policy' and not request_boundary(q.content)]
    return json.dumps({'recent_conversation': history,
                       'goal_types': [g['type'] for g in context['latest']['goals'] if not g['is_completed']],
                       'latest_request': message}, ensure_ascii=False)
