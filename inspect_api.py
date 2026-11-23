import urllib.request, json

url = 'https://be-vms.app.bio-experience.com/api/dashboard-visitor/overview?today=true&include-details=true&start-date=2026-11-23T00:00:00Z&end-date=2026-11-23T23:59:59Z'
token = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJodHRwOi8vc2NoZW1hcy54bWxzb2FwLm9yZy93cy8yMDA1LzA1L2lkZW50aXR5L2NsYWltcy9uYW1laWRlbnRpZmllciI6ImJjMDgyMGQ0LTAxMjMtNDRlMC1iNDdiLTUyMjZmYjk2ZTZkYyIsImh0dHA6Ly9zY2hlbWFzLnhtbHNvYXAub3JnL3dzLzIwMDUvMDUvaWRlbnRpdHkvY2xhaW1zL25hbWUiOiJkbGFmQGdtYWlsLmNvbSIsImh0dHA6Ly9zY2hlbWFzLm1pY3Jvc29mdC5jb20vd3MvMjAwOC8wNi9pZGVudGl0eS9jbGFpbXMvcm9sZSI6ImVhYzAzZmY5LWUxZGUtNGYyNy05YWZlLWFkZmZhOTA4ZmRmNiIsImh0dHA6Ly9zY2hlbWFzLnhtbHNvYXAub3JnL3dzLzIwMDkvMDkvaWRlbnRpdHkvY2xhaW1zL2FjdG9yIjoiRU1QTE9ZRUU6QUNDRVNTIiwianRpIjoiMTc0NTkzMzgtZGE2YS00ZWEwLTgzZjAtNGUyOWIzMjMyZWY0IiwiYXBwbGljYXRpb25faWQiOiIwNzRkZGMxMC05YjY2LTQ0NjYtODE5NS03YmY5NzI5MTQ2MDMiLCJleHAiOjE4MDE0MDM0MzAsImlzcyI6ImJpby1leHBlcmllbmNlLmNvbSIsImF1ZCI6ImJpby1leHBlcmllbmNlLmNvbSJ9.gnPKuMGwqG8mDAg6X2v6_gozeG0-DCL51ViLA_A9gJ4'

req = urllib.request.Request(url, headers={'Authorization': f'Bearer {token}'})
try:
    with urllib.request.urlopen(req) as r:
        data = json.loads(r.read().decode('utf-8'))
    kpi = data['collection']['kpi_summary']
    print('KPI total_active_visitor:', kpi.get('total_active_visitor'))
    print('KPI total_invited_guest:', kpi.get('total_invited_guest'))
    details = data['collection']['details']['active_visitors']
    print('details.active_visitors count:', len(details))
    for i, v in enumerate(details):
        print(f"{i+1}. Name: {v.get('visitor_name')} | Status: {v.get('visitor_status')} | Group: {v.get('group_name')} | Trx: {v.get('transaction_visitor_id')} | Created: {v.get('invitation_created_at')}")
except urllib.error.HTTPError as e:
    print('HTTPError:', e.code, e.read().decode('utf-8'))
