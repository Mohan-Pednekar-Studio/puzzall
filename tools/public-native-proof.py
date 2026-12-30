"""Exact input fingerprint and conservative cache for the admitted Nightly simulator proof."""
import datetime
import hashlib
import io
import json
import os
import re
import subprocess
import sys
import zipfile

REPO = 'Mohan-Pednekar-Studio/puzzall'
REPO_ID = 1504612837
WORKFLOW = '.github/workflows/native-validation.yml'
ARTIFACT = 'public-native-simulator-proof'
# Cache only the reviewed dependency closure of this exact project spec. New
# project source/package declarations still get proof, never a stale cache hit.
REVIEWED_SPEC_BLOB = 'd5b5330cbe0d9083902f6ea16ff7013f8eca0a6e'
REVIEWED_PACKAGE_BLOB = '800eeae0bf09318e3530607880894f699b5e263f'
INPUTS = (
    'ios/project-public.yml', 'ios/PuzzallPublic', 'ios/PuzzallPublicUITests',
    'ios/Puzzall/Views/Boards', 'ios/Puzzall/Views/Game/NumberPad.swift',
    'ios/Puzzall/Views/Shared/BoardControls.swift', 'ios/Puzzall/Theme/Theme.swift',
    'ios/Puzzall/Theme/Skies.swift', 'ios/Shared/PuzzleProgressGlyph.swift',
    'ios/Puzzall/Resources/Assets.xcassets', 'release-features.json', 'PuzzleCore/Package.swift', 'PuzzleCore/Sources',
)
HEX = re.compile(r'^[0-9a-f]{40}$')
DIGEST = re.compile(r'^[0-9a-f]{64}$')


def command(*args):
    return subprocess.check_output(args, stderr=subprocess.PIPE, timeout=30)


def fingerprint(source, workflow_sha, platform):
    if not HEX.fullmatch(source) or not HEX.fullmatch(workflow_sha):
        raise ValueError('Invalid immutable source')
    h = hashlib.sha256()
    for p in INPUTS:
        entry = command('git', 'ls-tree', '-r', '-z', source, '--', p)
        if not entry:
            raise ValueError('Missing public input ' + p)
        h.update(p.encode() + b'\0' + entry + b'\0')
    for p in (WORKFLOW, '.github/workflows/native-tests.yml', 'tools/public-native-proof.py'):
        h.update(p.encode() + b'\0' + command('git', 'show', workflow_sha + ':' + p) + b'\0')
    h.update(json.dumps(platform, sort_keys=True, separators=(',', ':')).encode())
    return h.hexdigest()


def positive(value):
    return type(value) is int and value > 0


def exact_rows(payload, key):
    rows = payload[key]
    count = payload['total_count']
    if (type(count) is not int or count < 0 or not isinstance(rows, list)
            or count != len(rows) or any(not isinstance(row, dict) or not positive(row.get('id')) for row in rows)
            or len({row['id'] for row in rows}) != count):
        raise ValueError('Incomplete or ambiguous evidence list')
    return rows


def valid_run(run, current_run):
    return (isinstance(run, dict) and positive(run.get('id')) and run['id'] != current_run
            and positive(run.get('run_attempt')) and isinstance(run.get('head_sha'), str)
            and HEX.fullmatch(run['head_sha']) and run.get('path') == WORKFLOW
            and run.get('event') == 'workflow_dispatch' and run.get('head_branch') == 'main'
            and run.get('status') == 'completed' and run.get('conclusion') == 'success'
            and run.get('repository', {}).get('id') == REPO_ID
            and run.get('head_repository', {}).get('id') == REPO_ID)


def receipt_matches(receipt, run, value):
    return (isinstance(receipt, dict) and set(receipt) ==
            {'schema', 'repository_id', 'source', 'fingerprint', 'run_id', 'run_attempt'}
            and type(receipt['schema']) is int and receipt['schema'] == 1
            and positive(receipt['repository_id']) and receipt['repository_id'] == REPO_ID
            and isinstance(receipt['source'], str) and HEX.fullmatch(receipt['source'])
            and receipt['fingerprint'] == value and positive(receipt['run_id'])
            and receipt['run_id'] == run['id'] and positive(receipt['run_attempt'])
            and receipt['run_attempt'] == run['run_attempt'])


def valid_artifact(a, run):
    wr = a.get('workflow_run', {})
    return (a.get('name') == ARTIFACT and a.get('expired') is False
            and positive(a.get('size_in_bytes')) and a['size_in_bytes'] <= 8192
            and isinstance(a.get('digest'), str) and re.fullmatch(r'sha256:[0-9a-f]{64}', a['digest'])
            and isinstance(wr, dict) and wr.get('id') == run['id']
            and wr.get('repository_id') == REPO_ID and wr.get('head_repository_id') == REPO_ID
            and wr.get('head_branch') == 'main' and wr.get('head_sha') == run['head_sha'])


def prior_proof(value, current_run, api, verify_source):
    """Any missing, expired, malformed, unauthorized or incomplete evidence returns false."""
    if not DIGEST.fullmatch(value) or not positive(current_run):
        return False
    try:
        # Receipt retention is 90 days. Bound discovery to that window; if even
        # this result is incomplete, perform real proof rather than infer a hit.
        since = (datetime.datetime.now(datetime.timezone.utc) - datetime.timedelta(days=90)).strftime('%Y-%m-%d')
        runs = exact_rows(api('repos/' + REPO + '/actions/workflows/native-validation.yml/runs?status=success&event=workflow_dispatch&branch=main&created=%3E%3D' + since + '&per_page=100'), 'workflow_runs')
        for run in runs:
            if not valid_run(run, current_run):
                continue
            artifacts = exact_rows(api('repos/' + REPO + '/actions/runs/' + str(run['id']) + '/artifacts?per_page=100'), 'artifacts')
            found = [a for a in artifacts if a.get('name') == ARTIFACT]
            if len(found) != 1 or not valid_artifact(found[0], run):
                continue
            raw = api('repos/' + REPO + '/actions/artifacts/' + str(found[0]['id']) + '/zip', raw=True)
            if len(raw) > 8192 or 'sha256:' + hashlib.sha256(raw).hexdigest() != found[0]['digest']:
                continue
            with zipfile.ZipFile(io.BytesIO(raw)) as z:
                if z.namelist() != ['public-native-simulator-proof.json'] or z.infolist()[0].file_size > 4096:
                    continue
                receipt = json.loads(z.read(z.namelist()[0]))
            if not receipt_matches(receipt, run, value) or not verify_source(receipt, run):
                continue
            # The cache is tied to the exact trusted reusable job and actual
            # passing test, not merely a job/step bearing a similar name.
            jobs = exact_rows(api('repos/' + REPO + '/actions/runs/' + str(run['id']) + '/attempts/' +
                       str(run['run_attempt']) + '/jobs?per_page=100'), 'jobs')
            expected = [j for j in jobs if j.get('name') == 'native-tests / iPhone and Apple Watch simulator tests']
            if len(expected) != 1:
                continue
            job = expected[0]
            # The REST attempt-scoped jobs endpoint binds the run attempt;
            # its public job schema does not promise a run_attempt field.
            # Reject any contradictory optional field, and require documented
            # run/head identity and terminal status from the exact endpoint.
            if (not positive(job.get('run_id')) or job['run_id'] != run['id']
                    or job.get('head_sha') != run['head_sha'] or job.get('head_branch') != 'main'
                    or ('run_attempt' in job and (not positive(job['run_attempt'])
                                                  or job['run_attempt'] != run['run_attempt']))
                    or job.get('status') != 'completed' or job.get('conclusion') != 'success'):
                continue
            steps = [s for s in job.get('steps', []) if s.get('name') == 'Prove public solo app on disposable iPhone simulator']
            if (len(steps) != 1 or not positive(steps[0].get('number'))
                    or steps[0].get('status') != 'completed' or steps[0].get('conclusion') != 'success'):
                continue
            latest = api('repos/' + REPO + '/actions/runs/' + str(run['id']))
            if (valid_run(latest, current_run)
                    and all(latest[k] == run[k] for k in ('id', 'run_attempt', 'head_sha'))):
                return True
    except (OSError, ValueError, KeyError, TypeError, AttributeError, subprocess.SubprocessError, zipfile.BadZipFile):
        return False
    return False


def gh_api(path, raw=False):
    output = command('gh', 'api', path)
    return output if raw else json.loads(output)


def platform():
    devices = json.loads(command('xcrun', 'simctl', 'list', 'devices', 'available', '-j'))['devices']
    # Select an actual supported iPhone type/runtime already installed on this runner.
    for runtime in sorted(devices, reverse=True):
        if '.iOS-' not in runtime:
            continue
        for device in devices[runtime]:
            if device.get('isAvailable') and device.get('name', '').startswith('iPhone') and device.get('deviceTypeIdentifier'):
                return dict(runtime=runtime, device_type=device['deviceTypeIdentifier'],
                            xcode=command('xcodebuild', '-version').decode(),
                            xcodegen=command('xcodegen', '--version').decode(),
                            runner=os.environ.get('RUNNER_OS', '') + '/' + os.environ.get('RUNNER_ARCH', ''))
    raise ValueError('No supported iPhone simulator runtime')


if __name__ == '__main__':
    source, workflow_sha = os.environ['SOURCE_SHA'], os.environ['GITHUB_SHA']
    if os.environ['GITHUB_REPOSITORY'] != REPO or int(os.environ['GITHUB_REPOSITORY_ID']) != REPO_ID:
        raise SystemExit('Wrong canonical identity')
    p = platform()
    if command('git', 'rev-parse', 'HEAD').decode().strip() != source:
        raise ValueError('Incorrect checked out source')
    if command('git', 'status', '--porcelain', '--untracked-files=no'):
        raise ValueError('Tracked checkout changed')
    value = fingerprint(source, workflow_sha, p)
    run_id, attempt = int(os.environ['GITHUB_RUN_ID']), int(os.environ['GITHUB_RUN_ATTEMPT'])
    cacheable = (command('git', 'rev-parse', source + ':ios/project-public.yml').decode().strip() == REVIEWED_SPEC_BLOB
                 and command('git', 'rev-parse', source + ':PuzzleCore/Package.swift').decode().strip() == REVIEWED_PACKAGE_BLOB)

    def verify_source(receipt, run):
        prior_source, prior_workflow = receipt['source'], run.get('head_sha', '')
        if not HEX.fullmatch(prior_workflow):
            return False
        command('git', 'merge-base', '--is-ancestor', prior_source, prior_workflow)
        return fingerprint(prior_source, prior_workflow, p) == value

    cached = cacheable and prior_proof(value, run_id, gh_api, verify_source)
    with open(os.environ['GITHUB_OUTPUT'], 'a') as out:
        for k, v in [('needed', 'false' if cached else 'true'), ('runtime', p['runtime']), ('device_type', p['device_type'])]:
            out.write(f'{k}={v}\n')
    with open(os.path.join(os.environ['RUNNER_TEMP'], 'public-native-simulator-proof.json'), 'w') as out:
        json.dump(dict(schema=1, repository_id=REPO_ID, source=source, fingerprint=value,
                       run_id=run_id, run_attempt=attempt), out)
