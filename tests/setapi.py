"""Scalar/remainder/dropdown creation and complete definition reads."""
import json
from urllib.parse import quote, urlencode


def exercise(call,board,snapshot,stored,fail,clear,roundtrip=True):
    path='/api/boards/'+quote(board,safe='')+'/custom-fields'
    cases=[{},dict(currencyCode='EUR'),
           dict(stringtemplateFormat='__card__ + "漢"\n\'literal\'',stringtemplateSeparator=''),
           dict(dropdownItems=[]),dict(dropdownItems=[dict(_id='z',name='First 漢'),dict(_id='A',name='Second'),dict(_id='a',name='Case distinct')]),
           dict(jiraDateOnly=True,jiraDateTime=False,openProjectDateOnly=True,
                openProjectDerivedDate=False,openProjectLink=True,openProjectFormattable=False,
                openProjectChoiceBinding='a0'*32,openProjectEmptyChoiceResource='versions',
                openProjectCommentKey='customComment12',openProjectScalarType='Integer'),
           dict(dropdownItems=[dict(_id='mapped',name='Mapped',openProjectLabel='漢',
                openProjectShort='M',openProjectUnweighted=False,openProjectWeight='-12.5E+3',
                openProjectParentHref='/api/v3/custom_field_items/2',openProjectHref='/api/v3/users/9')]),
           dict(jiraTimeField='remaining',jiraEstimateFieldId='customfield_12345678901234567890',jiraEstimateUnit='x'*78+'😀',future=dict(enabled=True,values=[None,'漢',3.5]))]
    for index,settings in enumerate(cases):
        data=dict(name='Settings '+str(index),type='currency',settings=settings,showOnCard=True)
        status,_,body=call('POST',path,data)
        assert status==200,(settings,status,body)
        identity=json.loads(body)['_id'];stored(identity,settings)
        status,_,body=call('GET',path+'/'+quote(identity,safe=''),None)
        assert status==200,(status,body)
        result=json.loads(body)
        assert result.get('settings')==settings,(result,settings)
        if roundtrip and any('openProjectHref' in item for item in settings.get('dropdownItems', [])):
            export_path='/api/boards/'+quote(board,safe='')+'/export?attachments=false'
            status,_,body=call('GET',export_path,None)
            assert status==200,(status,body)
            exported=next(field for field in json.loads(body)['customFields'] if field['_id']==identity)
            assert exported['settings']==settings,exported
            import_body={'board': {'title': 'Dropdown metadata round trip',
                                   'customFields': [exported]}}
            status,_,body=call('POST','/api/boards/import',import_body)
            assert status==200,(status,body)
            imported_id=json.loads(body)['_id']
            status,_,body=call('GET','/api/boards/'+quote(imported_id,safe='')+'/export?attachments=false',None)
            assert status==200,(status,body)
            imported,=json.loads(body)['customFields']
            assert imported['_id']!=identity and imported['settings']==settings,imported


        assert result['boardIds']==[board] and result['showOnCard'] is True,result
        assert isinstance(result['createdAt'],str) and result['createdAt'].endswith('Z'),result
        assert isinstance(result['modifiedAt'],str) and result['modifiedAt'].endswith('Z'),result
        assert '$s' not in result and '_wl_source' not in result
    settings=dict(currencyCode='USD',jiraTimeField='original',future=dict(flag=False),dropdownItems=[dict(_id="form ' 漢",name='Form option')])
    status,_,body=call('POST',path,urlencode(dict(name='Form settings',type='text',settings=json.dumps(settings))))
    assert status==200,(status,body)
    identity=json.loads(body)['_id'];stored(identity,settings)
    assert json.loads(call('GET',path+'/'+quote(identity,safe=''),None)[2])['settings']==settings
    invalid=[None,[],False,'bad',dict(currencyCode=7),dict(currencyCode='\0'),
             dict(stringtemplateFormat={}),dict(stringtemplateSeparator=None),
             dict(jiraTimeField='estimate'),dict(jiraEstimateFieldId='customfield_'),
             dict(jiraEstimateFieldId='customfield_１２'),dict(jiraEstimateFieldId='customfield_'+'1'*21),
             dict(jiraEstimateUnit='x'*79+'😀')]
    invalid.extend([
        dict(jiraDateOnly='true'), dict(openProjectLink=1), dict(openProjectDateOnly=None),
        dict(openProjectChoiceBinding='A'*64), dict(openProjectEmptyChoiceResource='users'),
        dict(openProjectCommentKey='customField01'), dict(openProjectScalarType='integer'),
    ])
    invalid += [dict(dropdownItems=value) for value in [None,{},False,'bad',[None],
        [dict(_id='one')],[dict(_id='',name='One')],[dict(_id='one',name=' ')],
        [dict(_id=1,name='One')],[dict(_id='one',name=1)],
        [dict(_id='one',name='One',extra=True)],
        [dict(_id='one',name='One',openProjectHref='/api/v3/users/01')],
        [dict(_id='one',name='One',openProjectWeight='1e12345')],
        [dict(_id='one',name='One',openProjectUnweighted='false')],
        [dict(_id='one',name='One',openProjectLabel='x'*501)],
        [dict(_id='one',name='One'),dict(_id='one',name='Again')]]]

    for settings in invalid:
        before=snapshot();status,_,body=call('POST',path,dict(name='Invalid settings',type='text',settings=settings))
        assert status==400,(settings,status,body)
        assert snapshot()==before,settings
    for raw in [b'{"name":"bad","settings":{"future":{"x":1,"x":2}}}',
                b'{"name":"bad","settings":{"future":1e999}}']:
        before=snapshot();assert call('POST',path,raw)[0]==400;assert snapshot()==before
    for stage in ['board','activity','dropdown']:
        fail(stage)
        try:
            before=snapshot()
            status,_,body=call('POST',path,dict(name='Settings rollback',type='currency',settings=dict(currencyCode='GBP',future=dict(flag=True),dropdownItems=[dict(_id='first',name='First'),dict(_id='second',name='Second')])))
            assert status==500,(stage,status,body)
            assert snapshot()==before,stage
        finally:clear()
    print('PASS: native/shared settings scalar/remainder JSON/form creation, complete metadata GET, Jira/UTF-16 validation, missing/empty/ordered dropdowns, invalid-item refusal and transactional rollback')
