"""
Redis Caching Configuration - Phase 3
"""
import os
from django.core.cache import cache

# Redis configuration
REDIS_URL = os.environ.get("REDIS_URL", "redis://localhost:6379/1")
CACHE_TTL_WORKOUT_PLANS = 300  # 5 minutes
CACHE_TTL_EXERCISES = 600  # 10 minutes
CACHE_TTL_USER_PREFERENCES = 1800  # 30 minutes
CACHE_TTL_CHALLENGES = 300  # 5 minutes

def get_workout_plan_cache_key(workout_id):
    """Generate cache key for workout plan"""
    return f"workout_plan:{workout_id}"

def get_exercise_cache_key(exercise_id):
    """Generate cache key for exercise"""
    return f"exercise:{exercise_id}"

def get_user_preferences_cache_key(user_id):
    """Generate cache key for user preferences"""
    return f"user_preferences:{user_id}"

def get_challenge_cache_key(challenge_id):
    """Generate cache key for challenge"""
    return f"challenge:{challenge_id}"

def get_user_badges_cache_key(user_id):
    """Generate cache key for user badges"""
    return f"user_badges:{user_id}"

def get_streak_cache_key(user_id):
    """Generate cache key for user streak"""
    return f"user_streak:{user_id}"

# Cache decorators
def cache_workout_plan(ttl=CACHE_TTL_WORKOUT_PLANS):
    """Decorator to cache workout plans"""
    def decorator(func):
        from functools import wraps

        @wraps(func)
        def wrapper(*args, **kwargs):
            workout_id = kwargs.get('workout_id') or args[0].id if args else None
            if not workout_id:
                return func(*args, **kwargs)

            cache_key = get_workout_plan_cache_key(workout_id)
            cached = cache.get(cache_key)

            if cached:
                print(f"Cache hit for workout plan: {workout_id}")
                return cached

            result = func(*args, **kwargs)
            cache.set(cache_key, result, ttl=ttl)
            print(f"Cached workout plan for {workout_id}")

            return result
        return wrapper
    return decorator

def cache_exercise(ttl=CACHE_TTL_EXERCISES):
    """Decorator to cache exercises"""
    def decorator(func):
        from functools import wraps

        @wraps(func)
        def wrapper(*args, **kwargs):
            exercise_id = kwargs.get('exercise_id') or args[0].id if args else None
            if not exercise_id:
                return func(*args, **kwargs)

            cache_key = get_exercise_cache_key(exercise_id)
            cached = cache.get(cache_key)

            if cached:
                print(f"Cache hit for exercise: {exercise_id}")
                return cached

            result = func(*args, **kwargs)
            cache.set(cache_key, result, ttl=ttl)
            print(f"Cached exercise: {exercise_id}")

            return result
        return wrapper
    return decorator

def cache_user_preferences(ttl=CACHE_TTL_USER_PREFERENCES):
    """Decorator to cache user preferences"""
    def decorator(func):
        from functools import wraps

        @wraps(func)
        def wrapper(*args, **kwargs):
            user_id = kwargs.get('user_id') or args[0].id if args else None
            if not user_id:
                return func(*args, **kwargs)

            cache_key = get_user_preferences_cache_key(user_id)
            cached = cache.get(cache_key)

            if cached:
                print(f"Cache hit for user preferences: {user_id}")
                return cached

            result = func(*args, **kwargs)
            cache.set(cache_key, result, ttl=ttl)
            print(f"Cached user preferences for {user_id}")

            return result
        return wrapper
    return decorator

# Initialize cache
def clear_all_caches():
    """Clear all caches"""
    cache.clear()
    print("All caches cleared")

def clear_workout_plan_caches():
    """Clear workout plan caches"""
    key_prefix = f"workout_plan:"
    keys = cache.get_many({k: None for k in [f"{key_prefix}{i}" for i in range(100)]})
    if keys:
        cache.delete_many(keys.keys())
        print(f"Cleared {len(keys)} workout plan caches")

def clear_exercise_caches():
    """Clear exercise caches"""
    key_prefix = "exercise:"
    keys = cache.get_many({k: None for k in [f"{key_prefix}{i}" for i in range(100)]})
    if keys:
        cache.delete_many(keys.keys())
        print(f"Cleared {len(keys)} exercise caches")
