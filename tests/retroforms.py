"""Guard the retro HTML4/no-JS/no-cookie kanban mutation pages."""
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
board = (ROOT / 'src/wlboard.pas').read_text(encoding='utf-8')
http = (ROOT / 'src/wlhttp.lpr').read_text(encoding='utf-8')

for route in (
    '/board/create',
    '/board/swimlane/create',
    '/board/list/create',
    '/board/card/create',
    '/board/card/update',
    '/board/comment/create',
    '/board/checklist/create',
    '/board/checklist/item',
):
    assert route in http, route

for form in (
    'board:create',
    'board:swimlane:create',
    'board:list:create',
    'board:card:create',
    'board:card:update',
    'board:comment:create',
    'board:checklist:create',
):
    assert form in board, form

assert 'Add board' in board or 'add-board' in board
assert 'Add Swimlane' in board or 'add-swimlane' in board
assert 'Add list' in board or 'add-list' in board
assert 'Add Card' in board or 'add-card' in board
assert '/allboards' in http
assert '<script' not in board.lower()

print('PASS: retro HTML4 kanban board/list/card/comment/checklist forms and routes are registered')
