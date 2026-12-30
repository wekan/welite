"""Check inventory failures and the list policy adapters in the server."""
import json
import re
import unittest
from routepol import ROOT, registrations, audit, unique, requirements


class RouteTests(unittest.TestCase):
    def test_shared_http_links(self):
        from hofhttp import check_catalog
        records = json.loads((ROOT/'security/hof.json').read_text(), object_pairs_hook=unique)['records']
        report = next(item for item in records if item['name'] == 'GroupGrantBleed')
        for bad in (False, 1, 'true', None):
            report['sharedHttpRegressionTest'] = bad
            with self.assertRaises(ValueError):
                check_catalog(records)
        report['sharedHttpRegressionTest'] = True
        report['httpRegressionTest'] = True
        with self.assertRaises(ValueError):
            check_catalog(records)

    def test_independent_card_findings(self):
        from hofhttp import check_catalog
        records = json.loads((ROOT/'security/hof.json').read_text(), object_pairs_hook=unique)['records']
        for name in ('ListLockBleed', 'RoleBleed'):
            report = next(item for item in records if item['name'] == name)
            findings = report['findings']
            for key in findings:
                report['findings'] = {k: v for k, v in findings.items() if k != key}
                with self.assertRaises(ValueError):
                    check_catalog(records)
            report['findings'] = findings
        check_catalog(records)

    def test_export_findings(self):
        from hofhttp import check_catalog
        records = json.loads((ROOT/'security/hof.json').read_text(), object_pairs_hook=unique)['records']
        check_catalog(records)
        report = next(item for item in records if item['name'] == 'CrossBoardExportBleed')
        original = report['findings']
        for broken in ({}, {'checklistScope': ['sameBoard']},
                       dict(original, delimitedExportPolicy=[]),
                       dict(original, delimitedExportPolicy=['instanceExportPolicy']),
                       dict(original, untested=['sameBoard'])):
            report['findings'] = broken
            with self.assertRaises(ValueError):
                check_catalog(records)

    def test_security_settings_translations(self):
        keys = [name+suffix for name in ('disable-all-import', 'disable-all-export', 'anonymize-export-users')
                for suffix in ('', '-description')]
        paths = list((ROOT/'i18n/data').glob('*.jsn'))
        self.assertTrue(paths)
        for path in paths:
            if path.is_symlink():
                continue
            catalog = json.loads(path.read_text(encoding='utf8'))
            for key in keys:
                self.assertTrue(catalog.get(key), (path, key))

    def test_inventory(self):
        line = "HTTPRouter.RegisterRoute('/a', rmPost, @Update);"
        routes = registrations(line)
        self.assertEqual(audit(routes, {}), ['POST /a'])
        with self.assertRaises(ValueError):
            registrations(line + '\n' + line)
        with self.assertRaises(ValueError):
            registrations(line.replace("'/a'", 'path'))
        with self.assertRaises(ValueError):
            audit(routes, {'POST /a': {'handler': 'Read'}})
        with self.assertRaises(ValueError):
            json.loads('{"a":1,"a":2}', object_pairs_hook=unique)

    def test_admin_guards(self):
        def body(filename, name):
            code = (ROOT/'src'/filename).read_text().split('\nimplementation')[-1]
            return re.search(r'^(?:function|procedure) ' + name + r'\(.*?^end;', code, re.M | re.S)[0]

        self.assertIn('IsTenantAdmin(', body('wladmin.pas', 'RequireTenantAdmin'))
        self.assertIn('T.IsAdmin', body('wladmin.pas', 'RequireGlobalAdmin'))
        self.assertIn('RequireTenantAdmin(', body('wldesign.pas', 'RequireDesigner'))
        self.assertIn('RequireGlobalAdmin(', body('wlwkweb.pas', 'Start'))
        for route, policy in json.loads((ROOT/'security/admin.json').read_text()).items():
            handler = policy['handler']
            if handler == 'HealthProbe':
                probe = body('wlhttp.lpr', handler)
                for marker in ('no-store', 'PRAGMA schema_version', 'ContentLength:=0'):
                    self.assertIn(marker, probe)
                continue
            if handler.startswith('Designer'):
                code = body('wldesign.pas', handler)
                self.assertIn('if not RequireDesigner(', code)
                if 'actionToken' in policy['checks']:
                    self.assertIn("'designer:" + route.split()[1] + "'", code)
            elif handler.startswith('WeKan'):
                code = body('wlwkweb.pas', handler)
                self.assertIn('if not Start(', code)
            else:
                code = body('wladmin.pas', handler)
                gate = 'RequireGlobalAdmin' if 'globalAdminTenant' in policy['checks'] else 'RequireTenantAdmin'
                self.assertIn('if not ' + gate + '(', code)
            if 'actionToken' in policy['checks']:
                self.assertIn('VerifyActionToken(', code)

    def test_settings_guards(self):
        code = (ROOT/'src/wlh5.pas').read_text().split('\nimplementation', 1)[1]
        def body(name):
            return code.split(name + '(', 1)[1].split('\nend;', 1)[0]
        gate = body('function SettingsAdministrator')
        for guard in ('ResolveTenant(', 'TenantOpen(', 'Html5User(', 'IsSiteAdmin('):
            self.assertIn(guard, gate)
        for route, policy in requirements().items():
            if route.startswith('POST /admin/settings/'):
                handler = body('procedure ' + policy['handler'])
                if 'SaveBoardPolicy(' in handler:
                    handler = body('procedure SaveBoardPolicy')
                self.assertIn('if SettingsAdministrator(', handler)
        for name, markers in {
            'Html5Support': ('not SignedIn and not PublicPage', 'not Enabled'),
            'Html5DismissAnnouncement': ('Html5User(', 'SiteAnnouncementVersion(', 'QuotedStr(S.UserId)'),
            'Html5Accessibility': ('if not Html5User(',),
            'Html5LogoutEndpoint': ('Html5User(', 'RevokeTokenSQL(', 'Html5ClearLoginCookie(')
        }.items():
            for marker in markers:
                self.assertIn(marker, body('procedure ' + name))

    def test_account_guards(self):
        web = (ROOT/'src/wlhttp.lpr').read_text()
        api = (ROOT/'src/wlapi.pas').read_text().split('\nimplementation', 1)[1]
        checks = {
            'HomeEndpoint': ['ValidateSession(', 'BoardListHtml('],
            'SignInEndpoint': ['ReserveLoginAttempt(', 'AuthenticateAccount(', 'IssueAccountToken(', 'CreateAuthenticatedSession('],
            'RegisterEndpoint': ['if T.IsAdmin then', 'ResolvedFactorPolicy(', 'disableRegistration', 'Profile,PolicyCondition'],
            'EnrollmentEndpoint': ['EnrollmentAdmission(', 'AuthenticateEnrollment(', 'StartOTPEnrollment(', 'EnrollmentBinding('],
            'EnrollmentConfirmEndpoint': ['EnrollmentBinding(', 'EnrollmentAdmission(', 'ConfirmOTPEnrollment('],
            'ApiLogin': ['ReserveLoginAttempt(', 'AuthenticateAccount(', 'IssueAccountToken('],
            'ApiLogout': ['ValidateLoginToken(', 'RevokeLoginSessionsSQL(', 'RevokeTokenSQL('],
            'ApiCreateToken': ['ApiAuth(', 'IsSiteAdmin(', "if Reason='' then", 'IssueLoginToken('],
            'ApiDeleteToken': ['ApiAuth(', 'IsSiteAdmin(', 'RevokeStoredTokenSQL(', 'BEGIN IMMEDIATE'],
            'ApiUser': ['ApiAuth(', 'QuotedStr(UserId)']
        }
        accounts = json.loads((ROOT/'security/accounts.json').read_text())
        self.assertEqual(set(checks), {policy['handler'] for policy in accounts.values()})
        for name, markers in checks.items():
            source, gate = (api, 'ApiTenant(') if name.startswith('Api') else (web, 'RequireTenant(')
            target = 'ShowHome' if name == 'HomeEndpoint' else name
            body = source.split('procedure ' + target + '(', 1)[1].split('\nend;', 1)[0]
            position = body.index(gate)
            for marker in markers:
                position = body.index(marker, position + 1)

    def test_compatibility_targets(self):
        adapters = json.loads((ROOT/'security/compat.json').read_text(), object_pairs_hook=unique)
        policies = requirements()
        self.assertEqual(set(adapters), {'github', 'gitea', 'trello', 'jira'})
        self.assertEqual(adapters['github']['routes'], adapters['gitea']['routes'])
        for key, api in adapters.items():
            self.assertTrue(api['base'].startswith('/api/compat/'+key))
            self.assertTrue(api['routes'])
            for route, targets in api['routes'].items():
                with self.subTest(api=key, route=route):
                    self.assertTrue(targets)
                    for target, handler in targets.items():
                        self.assertEqual(policies[target]['handler'], handler)
                        self.assertIn('apiAuth', policies[target]['checks'])
                        self.assertFalse(target.startswith('DELETE '))
                        if route.startswith('GET ') or route == 'POST /search':
                            self.assertTrue(target.startswith('GET '))
                    if route in ('DELETE /cards/:cardId', 'DELETE /issue/:issue'):
                        self.assertIn('ApiCardArchive', targets.values())

    def test_api_guards(self):
        code = (ROOT/'src/wlapi.pas').read_text().split('\nimplementation', 1)[1]
        def body(name):
            start = code.index('procedure ' + name + '(')
            stop = code.index('end;', start) if name in ('ApiOrgFeatures', 'ApiTeamFeatures', 'ApiIntegration') else code.index('\nend;', start)
            return code[start:stop]
        delegates = {'ApiIntegration': 'HandleIntegrations', 'ApiOrgFeatures': 'GroupFeatures',
                     'ApiTeamFeatures': 'GroupFeatures', 'ApiCopyList': 'ApiCopyContainer',
                     'ApiCopySwimlane': 'ApiCopyContainer'}
        policies = json.loads((ROOT/'security/board-api.json').read_text())
        for key, policy in policies.items():
            name = policy['handler']
            handler = body(name)
            if name in delegates:
                self.assertIn(delegates[name] + '(', handler)
                handler = body(delegates[name])
            self.assertIn('ApiTenant(', handler, key)
            if name == 'ApiPublicBoards':
                self.assertIn("permission=''public'' AND archived=0", handler)
                continue
            self.assertIn('apiAuth', policy['checks'], key)
            self.assertIn('ApiAuth(', handler, key)
            checks = policy['checks']
            if 'siteAdministration' in checks or 'selfOrSiteAdmin' in checks:
                self.assertIn('IsSiteAdmin(', handler, key)
            if 'boardRead' in checks:
                self.assertRegex(handler, r'Api(BoardGuard|AuthBoard)\(', key)
            if 'transactionScope' in checks and name not in ('ApiBoardDelete', 'ApiBulkCardLabels'):
                self.assertIn('BEGIN IMMEDIATE', handler, key)
        self.assertIn('ScopeBoardExpression(True)', body('BulkCardSelectionForUser'))
        self.assertIn('BoardArchivePermission(', code.split('function DeleteViewBoard(', 1)[1].split('\nend;', 1)[0])
        self.assertIn('VerifyActionToken(', body('HandleIntegrations'))
        self.assertIn('ScopeAdminExpression(True)', body('HandleIntegrations'))
        for handler in ('ApiEditRule', 'ApiDeleteRule', 'ApiCreateRule', 'ApiBoardCardSettings', 'ApiBoardViewWidths'):
            self.assertIn('ScopeAdminExpression(True)', body(handler))

    def test_browser_guards(self):
        http = (ROOT/'src/wlhttp.lpr').read_text()
        board = (ROOT/'src/wlboard.pas').read_text().split('\nimplementation', 1)[1]
        pages = (ROOT/'src/wldesign.pas').read_text().split('\nimplementation', 1)[1]
        fallback = http.split('procedure CatchAll(', 1)[1].split('\nend;', 1)[0]
        self.assertLess(fallback.index('ServeStatic('), fallback.index('RequireTenant('))
        self.assertLess(fallback.index('ValidateSession('), fallback.index('TryServePage('))
        self.assertIn('RoleAllows(', pages.split('function TryServePage(', 1)[1].split('\nend;', 1)[0])
        for route, policy in json.loads((ROOT/'security/browser.json').read_text()).items():
            name = policy['handler']
            if name in ('BrowserIntegrations', 'CatchAll'):
                continue
            handler = (board + http).split('procedure ' + name + '(', 1)[1].split('\nend;', 1)[0]
            self.assertIn('ValidateSession(', handler, route)
            if 'actionToken' in policy['checks']:
                self.assertIn('VerifyActionToken(', handler, route)
            if name == 'BoardEndpoint':
                self.assertIn('BoardHtml(', handler)
                handler = board.split('function BoardHtml(', 1)[1].split('\nend;', 1)[0]
            if 'boardRead' in policy['checks']:
                self.assertIn('BoardCanRead(', handler)

    def test_method_session_boundary(self):
        import methodpol
        catalog = methodpol.audit()
        self.assertEqual(catalog['public'], ['getPasswordPolicy'])
        html = (ROOT/'src/wlh5.pas').read_text()
        rules = (ROOT/'src/wlrules.pas').read_text()
        with self.assertRaises(ValueError):
            methodpol.inventory(html.replace("Name = 'getPasswordPolicy'", "Name = 'other'"), rules)
        with self.assertRaises(ValueError):
            methodpol.inventory(html.replace("Copy(Name, 1, 6) = 'rules.'", "Copy(Name, 1, 6) = 'other.'"), rules)

    def test_selection_list_guards(self):
        code = (ROOT/'src/wlh5.pas').read_text()
        move = code.split('function MoveSelectedBoardCards(', 1)[1].split('\nend;', 1)[0]
        self.assertIn('CheckSelectedLists(Db,UserId,Source,SourceLists,SourceChecks)', move)
        self.assertIn('CheckSelectedLists(Db,UserId,TargetBoard,', move)
        # Normal moves own the transaction. Replay passes the same guarded
        # statements to the history writer, which also commits the checkpoint.
        guarded = move.split('Sql := SourceChecks + TargetChecks + BeforeMove', 1)[1]
        self.assertIn("Db.Exec('BEGIN IMMEDIATE; '+Sql+'COMMIT;')", guarded)
        self.assertIn('PreparedMove^:=Sql;', guarded)
        replay = (ROOT/'src/wlrules.pas').read_text().split('function ReplayCardPosition(', 1)[1].split('\nend;', 1)[0]
        self.assertIn('PutSort,@Mutation)', replay)
        self.assertIn('Guard,Mutation,StackSql,Verify,Expect,Put)', replay)
        self.assertIn("Guard,Mutation,ListId,LaneId,True,'',Verify)", replay)
        api = (ROOT/'src/wlapi.pas').read_text().split('\nimplementation', 1)[1]
        edit = api.split('procedure ApiBulkCardEdit(', 1)[1].split('\nend;', 1)[0]
        self.assertIn('CardChange(T.Db,UserId,BoardId,Rows[0][0],Id,wlsec.EditCard,False,Permission)', edit)
        self.assertIn("SELECT CASE WHEN '+Permission+' AND '+Guard+", edit)
        self.assertIn('MoveReason,Error,Sql)', edit)
        bulk = api.split('procedure BulkCardSelectionForUser(', 1)[1].split('\nend;', 1)[0]
        self.assertIn('CheckSelectedLists(', bulk)
        self.assertEqual(bulk.count('Bindings+VerifyLists+'), 2)

    def test_copy_list_guards(self):
        code = (ROOT/'src/wlselect.pas').read_text().split('\nimplementation', 1)[1]
        card = code.split('function CopyRestCard(', 1)[1].split('\nend;', 1)[0]
        container = code.split('function CopyStandaloneContainer(', 1)[1].split('\nend;', 1)[0]
        for body, target in [(card,'DestList'), (container,'ExistingList')]:
            self.assertIn('ListChange(T.Db,UserId,DestBoard,'+target, body)
            self.assertIn('SelectionListGuards(T.Db,Graph.Objects', body)
            self.assertIn(':=ListGuards+', body)
        self.assertIn("BEGIN IMMEDIATE; '+ListGuards+Bindings", code)
        self.assertIn('Request.ContentFields,ListGuards+CloneGuards', code)

    def test_import_guards(self):
        forms = (ROOT/'src/wlh5.pas').read_text().split('\nimplementation', 1)[1]
        form = forms.split('procedure Html5ExternalImport(', 1)[1].split('\nend;', 1)[0]
        self.assertLess(form.index('if not Html5User('), form.index('case Source of'))
        formats = set(re.findall(r"^      '(\w+)': FormatName:=", form, re.M))
        groups = json.loads((ROOT/'security/imports.json').read_text(), object_pairs_hook=unique)
        self.assertEqual({'GET /import/' + name for name in formats},
                         set(groups['Html5ExternalImport']['routes']))
        api = (ROOT/'src/wlapi.pas').read_text().split('\nimplementation', 1)[1]
        wrapper = api.split('procedure ApiImportBoard(', 1)[1].split('\nend;', 1)[0]
        self.assertIn("ImportBoardRequest(aRequest,aResponse,Default(TWLTenant),'','','')", wrapper)
        importer = api.split('procedure ImportBoardRequest(', 1)[1].split('\nend;', 1)[0]
        for guard in ('ApiTenant(', 'ExternalImportSupported(', 'ApiAuth(', 'Html5User(',
                      'HTTPXRequestedWith', 'BoardCanWrite(', 'BoardCreationSettings('):
            self.assertIn(guard, importer)

    def test_attachment_guards(self):
        def body(name):
            unit = 'wlboard' if name.startswith(('Board', 'Rename')) else 'wlapi'
            code = (ROOT/'src'/(unit + '.pas')).read_text().split('\nimplementation', 1)[1]
            return re.search(r'^(?:function|procedure) ' + name + r'\(.*?^end;', code, re.M | re.S)[0]

        policies = requirements()
        groups = json.loads((ROOT/'security/attachments.json').read_text(), object_pairs_hook=unique)
        for handler, group in groups.items():
            code = body(handler)
            for key in group['routes']:
                self.assertEqual(policies[key]['handler'], handler)
            if handler.startswith('Api'):
                self.assertIn('ApiAuth(', code)
            if 'actionToken' in group['checks']:
                self.assertIn('VerifyActionToken(', code)
                self.assertIn('BoardCanWrite(', code)
            if 'session' in group['checks']:
                self.assertIn('ValidateSession(', code)
            if 'boardRead' in group['checks']:
                self.assertIn('BoardCanRead(', code)
            if 'boardGuard' in group['checks']:
                self.assertIn('ApiBoardGuard(', code)
            if handler in ('ApiAttachmentInfo', 'ApiAttachmentDownload'):
                self.assertIn('AttachmentReadAllowed(', code)
                self.assertIn('LoadAttachment(aResponse, T.Db, Id, R)', code)
            if handler == 'ApiCardAttachmentsList':
                self.assertIn('AssignedOnlyMember(', code)
                self.assertIn('CardAssignedTo(', code)
            if 'transactionScope' in group['checks']:
                target = ('StoreAttachment' if 'Upload' in handler else
                          'DeleteStoredAttachment' if 'Delete' in handler else 'RenameCardAttachment')
                self.assertIn(target + '(', code)
                write = body(target)
                if target == 'RenameCardAttachment':
                    self.assertIn('CardChange(', write)
                else:
                    self.assertIn('AttachmentPermission(', write)
                self.assertIn('BEGIN IMMEDIATE', write)
                self.assertIn('+Permission+', write if target == 'StoreAttachment' else write.split('BEGIN IMMEDIATE')[1])
        for name in ('ApiBoardAttachments', 'ApiCardAttachmentsList', 'BoardAttachmentsEndpoint'):
            self.assertIn('LiveAttachmentSQL(', body(name))
        self.assertIn('StoredCardPermission(', body('AttachmentPermission'))
        self.assertIn('ListChange(', body('AttachmentPermission'))

    def test_export_guards(self):
        code = (ROOT/'src/wlapi.pas').read_text().split('\nimplementation', 1)[1]
        selection = (ROOT/'src/wlselect.pas').read_text()
        self.assertIn('if not BoardCanExport(T.Db,UserId,BoardId)', code)
        self.assertIn('not BoardCanExport(T.Db,UserId,BoardId) or not BoardFieldExportAllowed', selection)
        groups = json.loads((ROOT/'security/exports.json').read_text(), object_pairs_hook=unique)
        policies = requirements()
        for handler, group in groups.items():
            name = 'BoardExport' if handler in ('ApiBoardExport', 'BrowserBoardExport') else handler
            body = re.search(r'^procedure ' + name + r'\(.*?^end;', code, re.M | re.S)[0]
            self.assertIn('NativeExportPolicy(', body, handler)
            if name != 'ApiAllBoardZip':
                self.assertIn('BoardDownloadAccess(', body, handler)
            if 'customFieldAccess' in group['checks']:
                self.assertIn('ReadRestBoardExport(', body, handler)
            scoped = handler in ('ApiScrumDailyReport', 'ApiScrumVelocityReport')
            self.assertEqual("BoardId,UserId,True,'',True)" in body.replace(' ', ''), scoped)
            for key in group['routes']:
                if scoped:
                    self.assertRegex(key, r'/charts/scrum(Daily|Velocity|Sprint)/export(PDF|Excel)$')
                    self.assertIn('viewerScopedCards', policies[key]['checks'])
                else:
                    self.assertIn('allCardsAllowed', policies[key]['checks'])

    def test_membership_guards(self):
        code = (ROOT/'src/wlapi.pas').read_text().split('\nimplementation', 1)[1]
        policies = requirements()
        domains = code.split('procedure ApiBoardDomains(', 1)[1].split('\nend;', 1)[0]
        self.assertIn("if (Method='GET') and not IsSiteAdmin(", domains)
        self.assertIn('if not MembershipPermission(', domains)
        self.assertEqual(domains.split('BEGIN IMMEDIATE', 1)[1].count("SELECT CASE WHEN '+Permission+"), 2)
        for key in ('POST /api/boards/:boardId/domains', 'DELETE /api/boards/:boardId/domains/:domain'):
            self.assertEqual(policies[key]['operation'], 'manageMembers')
        members = code.split('procedure ApiBoardMembers(', 1)[1].split('\nend;', 1)[0]
        self.assertIn('IsSiteAdmin(', members)
        self.assertIn('$.capabilities.seesAllCards', members)
        self.assertIn('if not Allowed then', members)
        for suffix, flag in [('add', 'True'), ('remove', 'False')]:
            key = 'POST /api/boards/:boardId/members/:userId/' + suffix
            self.assertEqual(policies[key]['operation'], 'manageMembers')
            self.assertIn('ApiBoardMembership(aRequest,aResponse,' + flag + ')', code)
        self.assertIn('BoardCanManageMembers(Db,Actor,BoardId) and BoardAdminPermission(', code)
        change = code.split('function ChangeBoardMembership(', 1)[1].split('\nend;', 1)[0]
        self.assertIn('if not MembershipPermission(T.Db,Actor,BoardId,Permission)', change)
        self.assertIn("SELECT CASE WHEN '+Permission+", change.split('BEGIN IMMEDIATE', 1)[1])
        self.assertIn('AdminCheck', change)

    def test_list_guards(self):
        policies = json.loads((ROOT/'security/routes.json').read_text(), object_pairs_hook=unique)
        code = (ROOT/'src/wlapi.pas').read_text().split('\nimplementation', 1)[1]

        def body(name):
            return re.search(r'^(?:function|procedure) ' + name + r'\(.*?^end;', code, re.M | re.S)[0]

        guard = (ROOT/'src/wlguard.pas').read_text().split('\nimplementation', 1)[1]
        stored = guard.split('function StoredCardPermission(', 1)[1].split('\nend;', 1)[0]
        self.assertIn('CardChange(', stored)
        self.assertIn('SELECT listId FROM cards', stored)
        self.assertIn('StoredCardPermission(', body('ChecklistPermission'))
        self.assertIn('CardChange(', body('ChangeCardAssignment'))
        self.assertIn('StoredCardPermission(', body('ToggleViewCardMember'))
        self.assertIn("SELECT CASE WHEN '+Permission+' AND '+Snapshot+", body('WriteCardAssignment'))
        self.assertIn('+Guard+TargetGuard+', body('CardAssignmentSql'))
        self.assertIn('ChecklistPermission(', body('RestChecklistPermission'))
        for key, policy in policies.items():
            if '/checklists' not in key:
                continue
            handler = body(policy['handler'])
            self.assertIn('ApiAuth(', handler)
            self.assertIn('RestChecklistPermission(', handler)
            if key.startswith('GET '):
                self.assertEqual(policy['operation'], 'readCard')
                continue
            self.assertEqual(policy['operation'], 'editCard')
            self.assertIn('sourceListPermission', policy['checks'])
            if key.startswith('DELETE '):
                target = 'DeleteViewChecklistItem' if ':item' in key else 'DeleteChecklistWithHistory'
                self.assertIn(target + '(', handler)
                handler = body(target)
                self.assertIn('ChecklistPermission(', handler)
            if key.startswith('POST '):
                self.assertIn('CommitChecklistCreation(T.Db,Permission,', handler)
            else:
                self.assertIn("BEGIN IMMEDIATE; SELECT CASE WHEN '+Permission+", handler)

        for name in ('CreateViewChecklist', 'AddViewChecklistItem'):
            self.assertIn('ChecklistPermission(', body(name))
            self.assertIn('CommitChecklistCreation(T.Db,Permission,', body(name))
        creation = body('CommitChecklistCreation')
        self.assertIn("Guard:='SELECT CASE WHEN ('+Permission+", creation)
        self.assertIn("BEGIN IMMEDIATE; '+Guard+Mutation+Guard+", creation)
        self.assertIn('FROM checklist_items WHERE checklistId=', creation)
        self.assertIn('FROM checklists WHERE id=', creation)
        self.assertIn('CreateLinkedCard(', body('CreateLinkedRestCard'))
        for name in ('ApiCards', 'ApiBulkCards', 'CreateLinkedCard'):
            self.assertIn('ListChange(', body(name))
            self.assertIn('CardPlacementGuard(', body(name))
        for name in ('ApiCards', 'ApiBulkCards'):
            self.assertIn('CardParentScope(', body(name))
            self.assertEqual(body(name).count('+ParentGuard+'), 2)

        for name in ('ApiCardComments', 'ApiCardComment'):
            self.assertIn('ApiCommentReadGuard(', body(name))
        self.assertIn('ApiBoardGuard(', body('ApiBoardComments'))
        self.assertIn('ApiBoardGuard(', body('ApiCommentReadGuard'))
        self.assertIn('CommentGrant(', body('ApiCommentReadGuard'))
        self.assertIn("Selector.StringField('card_assignees','userId')", body('CommentGrant'))
        posting = body('ApiCardComments').split('Code:=AddViewComment(', 1)[0]
        self.assertIn('CanCommentOnCard(', posting)
        self.assertIn('ApiChildrenBelong(', posting)
        self.assertNotIn('ApiBoardGuard(', posting)
        self.assertIn('CardCommentPermission(', body('AddViewComment'))
        self.assertIn('CardCommentPermission(', body('CommentChangePermission'))
        self.assertIn('CommentGrant(', body('CardCommentPermission'))
        self.assertIn('ParentListCondition(Db,UserId,BoardId,ListId,True)', body('CardCommentPermission'))
        self.assertIn('CommentModerationPermission(', body('CommentChangePermission'))
        self.assertIn('BoardAdminPermission(', body('CommentModerationPermission'))
        self.assertIn('$.restrictCommentEditing', body('CommentModerationPermission'))
        for name in ('EditViewComment', 'DeleteViewComment'):
            self.assertIn('CommentChangePermission(', body(name))
        for name in ('AddViewComment', 'EditViewComment', 'DeleteViewComment'):
            self.assertIn("BEGIN IMMEDIATE; SELECT CASE WHEN '+Permission+", body(name))
        edit = policies['PUT /api/boards/:boardId/lists/:listId/cards/:cardId']
        self.assertEqual(edit['operation'], 'editCard')
        update = body(edit['handler'])
        self.assertIn('CardChange(T.Db,UserId,BoardId,ParentRows[0][0],CardId,wlsec.EditCard,False,AccessGuard)', update)
        self.assertIn('ListChange(T.Db,UserId,NewBoardId,NewListId', update)
        self.assertIn("EditSql:='SELECT CASE WHEN '+AccessGuard+", update)
        self.assertIn("BEGIN IMMEDIATE; '+EditSql+MoveSql", update)
        self.assertIn('MoveError,EditSql)', update)
        for route, auth in [
            ('DELETE /api/boards/:boardId/lists/:listId/cards/:cardId', 'ApiBoardGuard'),
            ('DELETE /api/boards/:boardId/cards/bulk', 'ApiAuthBoard'),
        ]:
            policy = policies[route]
            self.assertEqual(policy['operation'], 'deleteCard')
            handler = body(policy['handler'])
            self.assertIn('if not ' + auth + '(', handler)
            self.assertIn('if not DeleteRestCard(', handler)
        deletion = body('DeleteRestCard')
        self.assertIn('CardChange(Db,UserId,BoardId,ParentList,CardId,wlsec.DeleteCard,False,Permission)', deletion)
        self.assertIn("Source.StringField('cards','listId')", deletion)
        self.assertIn("SELECT CASE WHEN '+Permission+", deletion.split('BEGIN IMMEDIATE', 1)[1])
        base = '/api/boards/:boardId/lists/:listId'
        for method, suffix, target, action in [
            ('POST', '/cards/:cardId/archive', 'ApiCardArchive', 'EditCard'),
            ('POST', '/cards/:cardId/unarchive', 'ApiCardArchive', 'EditCard'),
            ('PUT', '', 'ApiListEdit', 'WriteBoard'),
            ('POST', '/archive', 'ListArchive', 'WriteBoard'),
            ('POST', '/unarchive', 'ListArchive', 'WriteBoard'),
            ('DELETE', '', 'SoftRemoveViewList', 'DeleteList'),
        ]:
            policy = policies[method + ' ' + base + suffix]
            self.assertEqual(policy['operation'], action[0].lower() + action[1:])
            self.assertIn('sourceListPermission', policy['checks'])
            handler = body(policy['handler'])
            self.assertIn('if not ApiBoardGuard(', handler)
            if policy['handler'] != target:
                self.assertIn(target + '(T,UserId,', handler)
            write = body(target)
            if action == 'EditCard':
                self.assertIn('cardPermission', policy['checks'])
                guard = re.search(r'if not CardChange\(.*?wlsec\.EditCard,False,(\w+)\)', write)
            else:
                guard = re.search(r'if not WholeListChange\(.*?wlsec\.' + action + r',(\w+)(?:,BatchId)?\)', write)
            self.assertIsNotNone(guard)
            self.assertLess(guard.start(), write.index('BEGIN IMMEDIATE'))
            self.assertIn('+' + guard[1] + '+', write.split('BEGIN IMMEDIATE', 1)[1].split(' THEN 1', 1)[0])


if __name__ == '__main__':
    unittest.main()
