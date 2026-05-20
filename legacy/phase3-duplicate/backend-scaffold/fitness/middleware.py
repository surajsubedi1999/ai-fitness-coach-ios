"""
Middleware for performance monitoring and logging - Phase 3
"""
import time
import logging
from django.utils.deprecation import MiddlewareMixin
import json

logger = logging.getLogger('django.request')

class PerformanceLoggingMiddleware(MiddlewareMixin):
    """Middleware for request/response performance logging"""

    def process_request(self, request):
        """Start timer on request"""
        self.request_start = time.time()
        request.baseline = self.request_start

    def process_response(self, request, response):
        """Log request duration on response"""
        if hasattr(request, 'baseline'):
            duration = time.time() - request.baseline
            request.path = request.path
            response.duration = duration

            # Log slow requests (> 1 second)
            if duration > 1:
                logger.warning(
                    f"Slow request: {request.path} - {duration:.2f}s - Status: {response.status_code}",
                    extra={
                        'path': request.path,
                        'duration': duration,
                        'status': response.status_code
                    }
                )
            elif duration > 0.5:
                logger.info(
                    f"Request: {request.path} - {duration:.2f}s - Status: {response.status_code}",
                    extra={
                        'path': request.path,
                        'duration': duration,
                        'status': response.status_code
                    }
                )

            # Clear baseline
            del request.baseline

        return response

class CacheMiddleware(MiddlewareMixin):
    """Middleware for cache debugging"""

    def process_response(self, request, response):
        """Add cache headers"""
        response['Cache-Control'] = 'no-store, no-cache, must-revalidate'
        response['Pragma'] = 'no-cache'
        response['Expires'] = '0'
        return response

class RequestLoggingMiddleware(MiddlewareMixin):
    """Middleware for detailed request logging"""

    def process_request(self, request):
        """Log incoming request"""
        request.log_data = {
            'method': request.method,
            'path': request.path,
            'query': request.META.get('QUERY_STRING', ''),
            'content_length': request.content_length,
            'time': time.time()
        }

    def process_response(self, request, response):
        """Log outgoing response"""
        if hasattr(request, 'log_data'):
            response.log_data = request.log_data
            del request.log_data
        return response
