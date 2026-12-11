"""Checked settings parsing plus metadata-free typed definition serialization."""
import json
import os
from pathlib import Path
import subprocess
import sqlite3
import tempfile
root=Path(__file__).resolve().parents[1]
valid=[{},dict(dropdownItems=[]),dict(dropdownItems=[dict(_id='One',name='漢'),dict(_id='one',name='Case')]),dict(currencyCode='EUR'),dict(stringtemplateFormat='__card__ 漢',stringtemplateSeparator=''),
       dict(jiraTimeField='original',jiraEstimateFieldId='customfield_'+'1'*20,jiraEstimateUnit='x'*78+'😀'),
       dict(future=dict(flag=True,values=[None,'漢',3.5]))]
invalid=[None,[],False,'bad',dict(currencyCode=7),dict(currencyCode='\0'),dict(stringtemplateSeparator=None),
         dict(jiraTimeField='bad'),dict(jiraEstimateFieldId='customfield_'),dict(jiraEstimateFieldId='customfield_'+'1'*21),
         dict(jiraEstimateUnit='x'*79+'😀'),dict(dropdownItems=None),dict(dropdownItems=[dict(_id='one')]),dict(dropdownItems=[dict(_id='one',name='One'),dict(_id='one',name='Again')])]
boolean_settings = (
    'jiraDateOnly', 'jiraDateTime', 'openProjectDateOnly',
    'openProjectDerivedDate', 'openProjectLink', 'openProjectFormattable',
)
valid.extend(dict.fromkeys(boolean_settings, value) for value in (True, False))
invalid.extend({key: value} for key in boolean_settings for value in (0, 1, 'true', None))
valid.extend([
    dict(openProjectChoiceBinding='a0' * 32, openProjectEmptyChoiceResource='custom_options',
         openProjectCommentKey='customField1', openProjectScalarType='DateTime'),
    dict(openProjectCommentKey='customComment' + '9' * 16),
])
invalid.extend([
    dict(openProjectChoiceBinding='a' * 63), dict(openProjectChoiceBinding='A' * 64),
    dict(openProjectEmptyChoiceResource='users'), dict(openProjectScalarType='datetime'),
    dict(openProjectCommentKey='customField01'), dict(openProjectCommentKey='customField'),
    dict(openProjectCommentKey='customComment' + '1' * 17), dict(openProjectCommentKey='customComment1a'),
    dict(openProjectScalarType=None),
])
def dropdown(**metadata):
    return dict(dropdownItems=[dict(_id='option', name='Option', **metadata)])

valid.append(dropdown(openProjectWeight='+'+'9'*40+'.'+'1'*40+'E-1234',
                      openProjectHref='/api/v3/users/'+'9'*16,
                      openProjectParentHref='/api/v3/custom_field_items/1'))
for key in ('openProjectLabel', 'openProjectShort'):
    valid.append(dropdown(**{key: 'x' * 498 + '😀'}))
    invalid.append(dropdown(**{key: 'x' * 499 + '😀'}))
invalid.extend(dropdown(openProjectWeight=value) for value in ('', '+', '1.', '.1', '1e-', '1e12345', '9'*41, '1\n'))
invalid.extend([dropdown(openProjectHref='/api/v3/users/01'),
                dropdown(openProjectParentHref='/api/v3/users/1'),
                dropdown(openProjectHref='/api/v3/users/'+'9'*17)])
cases=[({},dict(ok=True,settings={}))]
cases += [(dict(settings=value),dict(ok=True,settings=value)) for value in valid]
cases += [(dict(settings=value),dict(ok=False)) for value in invalid]
cases.append((dict(settings=json.dumps(valid[-1])),dict(ok=True,settings=valid[-1])))
source={'_id':'field','settings':{'currencyCode':'EUR'},'modifiedAt':-1,
        '$s':{'$k':['_id','settings','modifiedAt'],'p':{'_id':{'t':'string'},'settings':{'t':'object','$s':{'$k':['currencyCode'],'p':{'currencyCode':{'t':'string'}}}},'modifiedAt':{'t':'date'}}}}
cases.append((dict(mode='document',document=json.dumps(source)),dict(_id='field',settings=dict(currencyCode='EUR'),modifiedAt='1969-12-31T23:59:59.999Z')))
with tempfile.TemporaryDirectory(prefix='wlcfspec-',dir=os.environ['TMPDIR']) as directory:
    native=Path(directory)/'native.db'
    with sqlite3.connect(native) as con:
        con.executescript((root/'src/schema.sql').read_text())
        con.execute("INSERT INTO custom_fields(id,name,type,currencyCode,stringtemplateFormat,stringtemplateSeparator,settings_json,readOnly,adminOnly,createdAt,modifiedAt) VALUES('read','Legacy','dropdown','EUR','__card__','',?, 1,1,'1970-01-01T00:00:00.000Z','1970-01-01T00:00:00.001Z')",(json.dumps(dict(jiraTimeField='remaining')),))
        con.executemany("INSERT INTO custom_field_boards VALUES('read',?)",[('b',),('a',)])
        con.executemany("INSERT INTO custom_field_dropdown_items(customFieldId,id,name,sort) VALUES('read',?,?,?)",[('one','漢',1),('two','Two',0)])
    native_expected=dict(_id='read',name='Legacy',type='dropdown',showOnCard=False,automaticallyOnCard=False,alwaysOnCard=False,readOnly=True,adminOnly=True,showLabelOnMiniCard=False,showSumAtTopOfList=False,createdAt='1970-01-01T00:00:00.000Z',modifiedAt='1970-01-01T00:00:00.001Z',boardIds=['a','b'],settings=dict(jiraTimeField='remaining',currencyCode='EUR',stringtemplateFormat='__card__',stringtemplateSeparator='',dropdownItems=[dict(_id='two',name='Two'),dict(_id='one',name='漢')]))
    cases.append((dict(mode='read',path=str(native),id='read'),native_expected))
    cases.append((dict(mode='read',path=str(native),id='missing'),None))
    for mode,flags in [('normal',[]),('checked',['-Cr','-Co','-Ci','-Sa'])]:
        out=Path(directory)/mode;out.mkdir()
        built=subprocess.run([os.environ.get('FPC','fpc'),'-B',*flags,'-Fu'+str(root/'src'),'-FU'+str(out),'-FE'+str(out),str(root/'tests/cfspec.lpr')],capture_output=True,text=True)
        assert built.returncode==0,built.stdout+built.stderr
        result=subprocess.run([str(out/'cfspec')],input='\n'.join(json.dumps(case) for case,_ in cases)+'\n',capture_output=True,text=True)
        assert result.returncode==0,result.stderr
        actual=[json.loads(line) for line in result.stdout.splitlines()]
        assert actual==[expected for _,expected in cases],(mode,actual,cases)
        print('PASS:',mode,'settings object/scalars/remainder, schema regex/UTF-16 limits, dropdown shape/identity validation and typed full-document JSON')
