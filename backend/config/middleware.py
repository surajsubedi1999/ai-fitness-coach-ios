from django.utils.cache import add_never_cache_headers


def private_api_responses(get_response):
    """Keep credentials and fitness data out of HTTP caches, including on errors."""
    def middleware(request):
        response = get_response(request)
        if request.path_info.startswith('/api/'):
            add_never_cache_headers(response)
        return response

    return middleware
