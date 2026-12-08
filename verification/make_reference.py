"""Export selected R_character cases from an existing Relationship Engine v1.12 checkout."""
from pathlib import Path
import json
import sys

if len(sys.argv) != 2:
    raise SystemExit('Usage: python verification/make_reference.py <v1.12-directory>')

engine_root = Path(sys.argv[1]).resolve()
sys.path.insert(0, str(engine_root))
from relationship_engine.config import load_config
from relationship_engine.engine import RelationshipEngine
from relationship_engine.models import FACTOR_NAMES

config = load_config(engine_root / 'config' / 'default.json')
fixtures = []
for personality in ('warm', 'reserved'):
    for kind, intensity, severity in [
        ('support', 1, 0), ('support', 0.65, 0),
        ('boundary_respect', 1, 0), ('boundary_violation', 1, 0.75)
    ]:
        engine = RelationshipEngine(config=config, personality=personality)
        event = {'event_id': 'e1', 'kind': kind, 'actor': 'user', 'intensity': intensity,
                 'severity': severity, 'reliability': 1, 'evidence': [{'message_id': 'm1', 'quote': kind}]}
        if kind == 'boundary_respect':
            event['boundary_mode'] = 'other_respect'
        engine.process({'turn_id': 't1', 'timestamp': '2026-12-08T21:00:00+08:00',
                        'messages': [{'id': 'm1', 'speaker': 'user', 'text': kind}],
                        'factors': {name: 1 for name in FACTOR_NAMES}, 'events': [event]})
        state = engine.snapshot()['R_character']
        fixtures.append({
            'personality': personality, 'event': {'kind': kind, 'intensity': intensity, 'severity': severity},
            'expected': {'trust': state['T'], 'disclosure': state['D'], 'boundary': state['B']}
        })

output = Path(__file__).with_name('python-reference.json')
output.write_text(json.dumps(fixtures, indent=2) + '\n', encoding='utf-8')
print(f'Exported {len(fixtures)} Python reference cases.')
