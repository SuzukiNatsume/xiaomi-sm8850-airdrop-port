"""Print Quick Share receive metrics from adb logcat -v epoch, omitting personal data."""
import argparse
import re
import subprocess
import sys
from decimal import Decimal


def measure(lines):
    starts = {}
    for line in lines:
        stamp = re.match(r'\s*(\d+\.\d+)\s', line)
        if not stamp:
            continue
        now = Decimal(stamp.group(1))
        if 'IncomingPayloadTransferStart(' in line:
            match = re.search(r'endpointId=([^, )]+)', line)
            if match:
                starts[match[1]] = (now, None)
                print('Transfer started', flush=True)
        elif 'Receiving upload for DvzipTransferId(' in line and len(starts) == 1:
            key = next(iter(starts))
            start, upload = starts[key]
            starts[key] = (start, upload or now)
        elif 'IncomingPayloadTransferEnd(' in line:
            match = re.search(r'endpointId=([^, )]+).*bytesReceived=(\d+).*status=(\d+)', line)
            if not match:
                continue
            key, size, status = match.groups()
            start, upload = starts.pop(key, (None, None))
            if start is None or status != '1' or now <= start:
                print(f'No complete timing, status={status}, received={size}', flush=True)
                continue
            for label, base in [('payload', start), ('upload', upload)]:
                if base and base < now:
                    duration = now - base
                    speed = int(size) / duration / 1000000
                    print(f'{label} {size} B in {duration} s, {speed:.3f} MB/s', flush=True)
        elif 'Decoded StartMoseyConfig:' in line:
            flags = re.findall(r'\b(?:daemon_amsdu|driver_ampdu|rate_adaptation)=(?:true|false)\b', line)
            if flags:
                print('Requested', *flags, flush=True)
        elif 'HW_AMPDU:' in line:
            print(' '.join(re.findall(r'HW_\w+: Some\(\w+\)', line)), flush=True)
        elif 'Failed to send SetStationInfo' in line:
            print('SetStationInfo failed', flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--adb', help='adb executable, otherwise read stdin')
    args = parser.parse_args()
    if args.adb:
        with subprocess.Popen([args.adb, 'logcat', '-v', 'epoch', '-T', '1', '-s',
                               'Mosey.A:I', 'NearbySharing:I', 'mosey_daemon:I'],
                              stdout=subprocess.PIPE, text=True, encoding='utf-8', errors='replace') as proc:
            try:
                measure(proc.stdout)
            finally:
                proc.terminate()
    else:
        measure(sys.stdin)
