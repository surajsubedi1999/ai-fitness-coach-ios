"""Offline, necessary but not sufficient checks for a review archive."""
import ipaddress
import plistlib
import sys
from pathlib import Path
from urllib.parse import urlsplit


def valid(raw):
    try:
        url = urlsplit(raw)
        host = (url.hostname or '').rstrip('.').lower()
        if (url.scheme != 'https' or url.username is not None or url.query or url.fragment
                or not host or url.port == 0 or any(c.isspace() for c in raw)):
            return False
        try:
            return ipaddress.ip_address(host).is_global
        except ValueError:
            return '.' in host and not host.endswith(('.local', '.test', '.invalid', '.localhost', '.example')) and not any(
                host == name or host.endswith('.' + name) for name in ('example.com', 'example.org', 'example.net'))
    except ValueError:
        return False


if __name__ == '__main__':
    info = plistlib.loads(Path(sys.argv[1]).read_bytes())
    missing = [key for key in ('FitnessAPIBaseURL', 'FitnessPrivacyURL', 'FitnessSupportURL')
               if not valid(info.get(key, ''))]
    if not info.get('FitnessAPIBaseURL', '').endswith('/api/') and 'FitnessAPIBaseURL' not in missing:
        missing.append('FitnessAPIBaseURL')
    if missing:
        sys.exit('Review blocked: missing or unsuitable HTTPS configuration: ' + ', '.join(missing))
    print('URL structure passed. Verify live content, service behavior and signing separately.')
