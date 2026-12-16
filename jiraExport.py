import requests
from requests.auth import HTTPBasicAuth
import pandas as pd
import json
import os

# ======== CONFIGURE THESE ========
BASE_URL = "https://yourtenant.atlassian.net"  # your Jira Cloud URL
EMAIL = "you@example.com"
API_TOKEN = "##APITOKENHERE##"
OUTPUT_DIR = "jiraExport"
# ================================

auth = HTTPBasicAuth(EMAIL, API_TOKEN)
headers = {"Accept": "application/json"}

# All endpoints we want to pull
endpoints = {
    "projects": "/rest/api/3/project/search",
    "issue_types": "/rest/api/3/issuetype",
    "issue_type_schemes": "/rest/api/3/issuetypescheme",
    "custom_fields": "/rest/api/3/field",
    "workflows": "/rest/api/3/workflowscheme",
    "screens": "/rest/api/3/screens",
    "screen_schemes": "/rest/api/3/screenscheme",
    "field_config_schemes": "/rest/api/3/fieldconfigurationscheme",
    "field_configs": "/rest/api/3/fieldconfiguration",
    "permission_schemes": "/rest/api/3/permissionscheme",
    "notification_schemes": "/rest/api/3/notificationscheme"
}

# Ensure output dir exists
os.makedirs(OUTPUT_DIR, exist_ok=True)

def flatten_json_to_dataframe(data):
    """
    Flatten JSON to a Pandas DataFrame (very basic).
    If 'values' or 'issues' key exists, use that list.
    """
    if isinstance(data, dict):
        if "values" in data:  # common pattern
            data = data["values"]
        elif "issues" in data:
            data = data["issues"]
        else:
            # wrap single dict in list
            data = [data]
    if isinstance(data, list):
        return pd.json_normalize(data)
    else:
        return pd.DataFrame([data])

for name, endpoint in endpoints.items():
    print(f"Fetching {name}...")
    url = f"{BASE_URL}{endpoint}"
    r = requests.get(url, headers=headers, auth=auth, verify=False)
    if r.status_code != 200:
        print(f"Failed to fetch {name}: {r.status_code} {r.text}")
        continue
    json_data = r.json()

    # Save JSON
    json_file = os.path.join(OUTPUT_DIR, f"{name}.json")
    with open(json_file, "w") as f:
        json.dump(json_data, f, indent=2)

    # Convert to CSV
    df = flatten_json_to_dataframe(json_data)
    csv_file = os.path.join(OUTPUT_DIR, f"{name}.csv")
    df.to_csv(csv_file, index=False)
    print(f"Saved {name} to {json_file} and {csv_file}")

print("=== Export Complete ===")

