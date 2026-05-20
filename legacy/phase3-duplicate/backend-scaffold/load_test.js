import http from 'k6/http';
import { check, sleep, timing } from 'k6';

// API endpoint
export let options = {
  stages: [
    { duration: '3m', target: '20 rps' },
    { duration: '5m', target: '50 rps' },
    { duration: '5m', target: '100 rps' }
  ]
};

export default function () {
  const startTime = performance.now();

  // Workout plan generation (most common endpoint)
  const workoutResponse = http.post('http://localhost:8000/api/workout-plans/generate/', {
    method: 'full_body',
    duration: 30,
    intensity: 'medium',
    equipment: ['bodyweight']
  }, {
    headers: {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer test-token'
    }
  });

  const workoutStatus = check(workoutResponse, {
    'workout status is 200': (r) => r.status === 200,
    'workout response time < 1s': (r) => r.timings.duration < 1000,
    'workout response size > 0': (r) => r.body.length > 0
  });

  if (!workoutStatus) {
    console.error('Workout plan generation failed');
  }

  // Exercise library fetch
  const exercisesResponse = http.get('http://localhost:8000/api/exercises/library/', {});

  const exercisesStatus = check(exercisesResponse, {
    'exercises status is 200': (r) => r.status === 200,
    'exercises response time < 1s': (r) => r.timings.duration < 1000
  });

  if (!exercisesStatus) {
    console.error('Exercise library fetch failed');
  }

  // Sleep between requests
  sleep(1);

  // Calculate timing
  const endTime = performance.now();
  const duration = endTime - startTime;

  console.log(`Request completed in ${duration.toFixed(2)}ms`);
}

// Summary callback
export function handleSummary(data) {
  return {
    'stdout': text Summary,
    'json': JSON
  }
}
