import json

try:
    with open('response_overview.json', encoding='utf-16') as f:
        data = json.load(f)
except Exception:
    with open('response_overview.json', encoding='utf-8', errors='ignore') as f:
        data = json.load(f)

kpi = data['collection']['kpi_summary']
print('KPI total_active_visitor:', kpi.get('total_active_visitor'))
print('KPI total_invited_guest:', kpi.get('total_invited_guest'))
print('KPI total_my_schedule:', kpi.get('total_my_schedule'))
details = data['collection']['details']['active_visitors']
print('details.active_visitors count:', len(details))
for i, v in enumerate(details):
    print(f"{i+1}. Name: {v.get('visitor_name')} | Status: {v.get('visitor_status')} | Group: {v.get('group_name')} | Trx: {v.get('transaction_visitor_id')} | ID: {v.get('id')}")
