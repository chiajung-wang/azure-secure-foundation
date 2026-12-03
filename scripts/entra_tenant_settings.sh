#!/usr/bin/env bash
# Sets the Entra ID tenant authorization policy (DEC-020).
# The azuread provider has no resource for this policy, so this script uses
# Microsoft Graph. Run it as a Global Administrator.
#
# Usage:
#   scripts/entra_tenant_settings.sh          # show the current settings
#   scripts/entra_tenant_settings.sh apply    # set the settings, then show them
set -euo pipefail

url="https://graph.microsoft.com/v1.0/policies/authorizationPolicy"

# Restricted guest role: guests can read only their own directory objects.
guest_role_restricted="2af84b1e-32c8-42b7-82bc-daa82404023b"

show() {
  az rest --method get --url "$url" --query "{
    allowInvitesFrom: allowInvitesFrom,
    guestUserRoleId: guestUserRoleId,
    allowedToCreateApps: defaultUserRolePermissions.allowedToCreateApps,
    allowedToCreateSecurityGroups: defaultUserRolePermissions.allowedToCreateSecurityGroups,
    allowedToCreateTenants: defaultUserRolePermissions.allowedToCreateTenants,
    permissionGrantPoliciesAssigned: defaultUserRolePermissions.permissionGrantPoliciesAssigned
  }" -o json
}

if [[ "${1:-}" == "apply" ]]; then
  # User consent: remove the ManagePermissionGrantsForSelf policies.
  # Keep the policies for resources that the user owns (Teams chats and teams).
  az rest --method patch --url "$url" --headers "Content-Type=application/json" --body "{
    \"allowInvitesFrom\": \"adminsAndGuestInviters\",
    \"guestUserRoleId\": \"${guest_role_restricted}\",
    \"defaultUserRolePermissions\": {
      \"allowedToCreateApps\": false,
      \"allowedToCreateSecurityGroups\": false,
      \"allowedToCreateTenants\": false,
      \"permissionGrantPoliciesAssigned\": [
        \"ManagePermissionGrantsForOwnedResource.microsoft-dynamically-managed-permissions-for-team\",
        \"ManagePermissionGrantsForOwnedResource.microsoft-dynamically-managed-permissions-for-chat\"
      ]
    }
  }"
fi

show
