-- ============================================================
--  Microsoft Entra + Azure support content
--  Run AFTER supabase-schema.sql (and supabase-security-fix.sql on old installs).
--  Safe to re-run: existing rows are left alone, so your edits are kept.
--  Guides are a starting point. Verify against Microsoft Learn: portals change.
-- ============================================================

alter table public.support_categories add column if not exists suite text not null default 'general';
alter table public.support_issues add column if not exists audience text not null default 'user';

alter table public.support_issues drop constraint if exists support_issues_audience_check;
alter table public.support_issues add constraint support_issues_audience_check check (audience in ('user','admin'));

-- Administrator runbooks are visible to admins only
drop policy if exists "Authenticated users can view support issues" on public.support_issues;
create policy "Authenticated users can view support issues"
  on public.support_issues for select
  using (auth.role() = 'authenticated' and (audience = 'user' or public.is_admin(auth.uid())));

insert into public.support_categories (id,suite,label,description,icon,color,sort_order) values
('entra-signin','entra','Sign-in & MFA','MFA, passkeys, passwords','ti-fingerprint','#38bdf8',200),
('entra-access','entra','Access & Policy','Conditional Access, roles, risk','ti-shield-lock','#818cf8',210),
('entra-apps','entra','Apps & SSO','SSO, consent, provisioning','ti-apps','#c084fc',220),
('entra-hybrid','entra','Devices & Hybrid','Join, sync, Domain Services','ti-devices','#2dd4bf',230),
('entra-governance','entra','Governance','PIM, packages, reviews','ti-gavel','#facc15',240),
('entra-network','entra','Network Access','Internet & Private Access','ti-world-bolt','#4ade80',250),
('entra-external','entra','External & Verified','Guests, External ID, agents','ti-users-group','#fb923c',260),
('azure-manage','azure','Manage & Cost','RBAC, Policy, quota, billing','ti-settings-cog','#60a5fa',270),
('azure-compute','azure','Compute & AVD','VMs, scale sets, desktops','ti-server','#38bdf8',280),
('azure-network','azure','Networking','VNet, DNS, VPN, load balancing','ti-network','#34d399',290),
('azure-data','azure','Storage & Data','Storage, SQL, Cosmos DB','ti-database','#fbbf24',300),
('azure-apps','azure','Apps & Integration','App Service, Functions, APIs','ti-cloud-code','#a78bfa',310),
('azure-containers','azure','Containers','AKS, Container Apps, ACR','ti-box','#22d3ee',320),
('azure-security','azure','Security','Key Vault, Defender, Sentinel','ti-lock-access','#f87171',330),
('azure-ops','azure','Monitor & Recovery','Logs, alerts, backup, DR','ti-activity-heartbeat','#f472b6',340),
('azure-devops','azure','Deploy & Automate','Bicep, Terraform, CLI, CI/CD','ti-git-branch','#a3e635',350),
('azure-ai','azure','AI & Analytics','AI services, data pipelines','ti-sparkles','#e879f9',360)
on conflict (id) do nothing;

insert into public.support_issues (id,category_id,audience,title,description,icon,sort_order,steps) values
('u-mfa-new-phone','entra-signin','user','New or lost phone (MFA)','Cannot approve sign-ins after changing phone','ti-device-mobile',200,$json$[
 {
  "s": "If your phone was lost or stolen, contact IT now so they can remove it and end your active sessions.",
  "tip": null
 },
 {
  "s": "If you can still sign in another way (security key, text message, other device), open https://mysignins.microsoft.com/security-info.",
  "tip": null
 },
 {
  "s": "Choose Add sign-in method, pick Microsoft Authenticator, and follow the prompts on your new phone.",
  "tip": null
 },
 {
  "s": "Test the new method in a private browser window, then delete the old phone from the list.",
  "tip": null
 },
 {
  "s": "If you cannot sign in at all, raise a ticket. IT must verify your identity before resetting your sign-in methods.",
  "tip": null
 }
]$json$::jsonb),
('u-mfa-unexpected','entra-signin','user','Unexpected MFA prompt','A sign-in request you did not start','ti-alert-octagon',210,$json$[
 {
  "s": "Deny the request. Never approve a prompt or enter a number for a sign-in you did not start.",
  "tip": "Do not give any code to a caller, even one claiming to be IT."
 },
 {
  "s": "If your app offers \"No, it's not me\" or a report option, use it.",
  "tip": null
 },
 {
  "s": "From a trusted device, change your password.",
  "tip": null
 },
 {
  "s": "Open https://mysignins.microsoft.com and review recent activity and your security info. Remove nothing yet if IT needs to investigate; note anything unfamiliar.",
  "tip": null
 },
 {
  "s": "Raise a Critical ticket with the time of the prompt, and tell IT by phone if you can.",
  "tip": null
 }
]$json$::jsonb),
('u-password-reset','entra-signin','user','Reset my work password (SSPR)','Forgotten password or locked account','ti-password',220,$json$[
 {
  "s": "Go to https://passwordreset.microsoftonline.com and enter your work email address.",
  "tip": null
 },
 {
  "s": "Verify with the methods you registered. If the page says reset is not enabled or you are not registered, raise a ticket.",
  "tip": null
 },
 {
  "s": "If your account is locked from too many attempts, wait before trying again.",
  "tip": "Repeated retries can extend the lockout."
 },
 {
  "s": "After resetting, sign in again on your phone, Outlook, Teams and VPN so old saved passwords do not lock you again.",
  "tip": null
 }
]$json$::jsonb),
('u-blocked-ca','entra-signin','user','"You can''t get there from here"','Sign-in blocked or device not allowed','ti-ban',230,$json$[
 {
  "s": "On the error page, expand More details. Copy the error code (often AADSTS53003 or AADSTS53000), Request ID, Correlation ID and time.",
  "tip": null
 },
 {
  "s": "Confirm you are using your work device and your work browser profile. Private windows can hide the device from the check.",
  "tip": null
 },
 {
  "s": "On a work Windows PC, open Settings > Accounts > Access work or school and confirm your work account is connected.",
  "tip": null
 },
 {
  "s": "If your PC is managed, open Company Portal and sync the device, or check its compliance status there.",
  "tip": null
 },
 {
  "s": "Raise a ticket with the details from step 1.",
  "tip": "Do not try to get around the block. It is a company security policy."
 }
]$json$::jsonb),
('u-app-approval','entra-apps','user','"Need admin approval" for an app','An app asks for permission you cannot grant','ti-user-check',240,$json$[
 {
  "s": "Note the app name, publisher and why you need it.",
  "tip": null
 },
 {
  "s": "If you see a Request approval button, enter your business reason and submit it.",
  "tip": null
 },
 {
  "s": "If there is no button, raise a ticket with the app name, its web address and any AADSTS code.",
  "tip": null
 },
 {
  "s": "Do not sign up with a personal account to get around the approval step for work data.",
  "tip": null
 }
]$json$::jsonb),
('u-app-access','entra-governance','user','Request access to an app or group','Missing access, or "not assigned to a role"','ti-key',250,$json$[
 {
  "s": "Open https://myaccess.microsoft.com and look for an access package that includes what you need.",
  "tip": null
 },
 {
  "s": "If you find one, select Request, give a business reason and submit.",
  "tip": null
 },
 {
  "s": "After approval, sign out of the app and sign back in. Access can take a while to appear.",
  "tip": null
 },
 {
  "s": "If nothing is listed, or you see AADSTS50105, raise a ticket naming the app and your manager.",
  "tip": null
 }
]$json$::jsonb),
('u-private-access','entra-network','user','Global Secure Access not connecting','Cannot reach internal apps or sites','ti-world-off',260,$json$[
 {
  "s": "Confirm that normal internet works.",
  "tip": null
 },
 {
  "s": "Check the Global Secure Access client icon in the system tray. If it shows disabled or signed out, enable it or sign in with your work account.",
  "tip": null
 },
 {
  "s": "Pause any other VPN unless IT told you to run both.",
  "tip": null
 },
 {
  "s": "Restart your PC and try the internal app again.",
  "tip": null
 },
 {
  "s": "If it still fails, raise a ticket with the app address, the time, the client status and a screenshot. IT may ask you to collect client logs.",
  "tip": null
 }
]$json$::jsonb),
('u-avd','azure-compute','user','Cannot connect to Azure Virtual Desktop','Remote desktop or Cloud PC will not open','ti-device-desktop-share',270,$json$[
 {
  "s": "Confirm your internet connection works and try another network if you can.",
  "tip": null
 },
 {
  "s": "Update Windows App (or the remote desktop client your company uses), then sign out and back in with your work account.",
  "tip": null
 },
 {
  "s": "Try the web client at https://windows.cloud.microsoft to see whether the problem is your local app.",
  "tip": null
 },
 {
  "s": "If your session is stuck, use the Restart option for your desktop if one is offered. Unsaved work in the session can be lost.",
  "tip": null
 },
 {
  "s": "Raise a ticket with the error message, error code, desktop name and time.",
  "tip": null
 }
]$json$::jsonb),
('a-signin-error','entra-signin','admin','Investigate any sign-in failure (AADSTS)','Start here for sign-in problems','ti-search',280,$json$[
 {
  "s": "Get the UPN, UTC time, app, AADSTS code and Correlation ID.",
  "tip": null
 },
 {
  "s": "In the Entra admin center open Entra ID > Monitoring & health > Sign-in logs. Check the interactive, non-interactive, service principal and managed identity tabs.",
  "tip": "Reports Reader is enough to read sign-in logs. Retention depends on licence."
 },
 {
  "s": "Or use Graph PowerShell: `Connect-MgGraph -Scopes AuditLog.Read.All` then `Get-MgAuditLogSignIn -Filter \"userPrincipalName eq 'user@contoso.com'\" -Top 20` (needs Entra ID P1 or higher).",
  "tip": null
 },
 {
  "s": "Open the event and read Failure reason, Authentication Details, Conditional Access and Device info.",
  "tip": null
 },
 {
  "s": "Look the code up at https://login.microsoftonline.com/error. Common: 50126 bad credentials, 50053 locked or blocked IP, 50057 disabled, 50076/50079 MFA required or registration needed, 53000 non-compliant device, 53003 blocked by Conditional Access.",
  "tip": null
 },
 {
  "s": "Change only what the evidence points to, then reproduce and confirm a successful log entry.",
  "tip": null
 }
]$json$::jsonb),
('a-ca-block','entra-access','admin','Conditional Access blocking users','Unexpected block, prompt or lockout','ti-shield-x',290,$json$[
 {
  "s": "Open the failed sign-in and check the Conditional Access tab. Identify each policy with result Failure, and the grant or session control that failed.",
  "tip": null
 },
 {
  "s": "Use the What If tool with the same user, app, platform, location and client app.",
  "tip": null
 },
 {
  "s": "Compare the sign-in details with the policy: device ID present, compliance state, named location and client type.",
  "tip": null
 },
 {
  "s": "Check Audit logs for recent policy, group or named location changes.",
  "tip": null
 },
 {
  "s": "Fix the user, device or targeting. Test changed policies in Report-only mode first, with a pilot group.",
  "tip": "Avoid open-ended exclusions. Keep emergency access accounts protected and monitored. Record the previous setting for rollback."
 },
 {
  "s": "Confirm in sign-in logs that the intended policy now applies and nothing else widened.",
  "tip": null
 }
]$json$::jsonb),
('a-mfa-reset','entra-signin','admin','Reset or re-register user MFA','Lost phone, new device, passkey problems','ti-refresh',300,$json$[
 {
  "s": "Verify the user's identity through your approved process before changing anything.",
  "tip": "MFA reset requests are a common social engineering route."
 },
 {
  "s": "Open Entra ID > Users > the user > Authentication methods. Authentication Administrator covers non-admin users; admins need Privileged Authentication Administrator.",
  "tip": null
 },
 {
  "s": "If a device was lost or compromise is suspected, revoke sessions. Remove the lost method.",
  "tip": null
 },
 {
  "s": "Issue a time-limited Temporary Access Pass (the TAP policy must be enabled for the user), and send it through a separate verified channel.",
  "tip": null
 },
 {
  "s": "Have the user register a new method, preferably phishing-resistant (passkey, security key, Windows Hello for Business). Confirm with a sign-in.",
  "tip": null
 }
]$json$::jsonb),
('a-risky-user','entra-access','admin','Risky user or suspected compromise','ID Protection alerts, strange sign-ins','ti-user-exclamation',310,$json$[
 {
  "s": "Review ID Protection > Risky users, Risky sign-ins and Risk detections. Record the evidence before changing anything.",
  "tip": null
 },
 {
  "s": "Contain: disable the account if needed, revoke sessions with `Revoke-MgUserSignInSession -UserId user@contoso.com`, and reset the password. Access tokens already issued can stay valid until they expire unless the app supports continuous access evaluation. Hybrid users also need an on-premises reset.",
  "tip": null
 },
 {
  "s": "Review authentication methods, registered devices, app consents, mailbox rules and forwarding, role assignments and new app credentials.",
  "tip": null
 },
 {
  "s": "Search Audit logs for changes made by the account.",
  "tip": null
 },
 {
  "s": "Only then confirm compromised or dismiss the risk, according to the findings. Follow your incident response plan.",
  "tip": null
 }
]$json$::jsonb),
('a-app-sso','entra-apps','admin','SAML or OIDC single sign-on failing','Redirect, issuer, claim or certificate errors','ti-plug-connected-x',320,$json$[
 {
  "s": "Capture the AADSTS code, the app ID or entity ID in the request, and the tenant used.",
  "tip": null
 },
 {
  "s": "AADSTS700016: the app was not found in that tenant. Check the client ID or identifier, the authority/tenant, and that a service principal exists.",
  "tip": null
 },
 {
  "s": "AADSTS50011: add the exact redirect or reply URL to the app registration or SAML configuration. Check scheme, path, case and trailing slash.",
  "tip": null
 },
 {
  "s": "For SAML, compare Identifier, Reply URL, NameID and claims with the vendor settings, and check the active signing certificate expiry.",
  "tip": null
 },
 {
  "s": "AADSTS50105: assign the user or a supported group to the enterprise application.",
  "tip": null
 },
 {
  "s": "Test with a pilot user and save a record of the previous values.",
  "tip": null
 }
]$json$::jsonb),
('a-app-secret','entra-apps','admin','App authentication broken (secret or certificate)','Daemon app, API or automation fails','ti-certificate-off',330,$json$[
 {
  "s": "AADSTS7000222 means expired secret; 7000215 means invalid secret. A frequent mistake is using the secret ID instead of the secret value.",
  "tip": null
 },
 {
  "s": "List credentials: `az ad app credential list --id <app-id>` and, for certificates, add `--cert`.",
  "tip": null
 },
 {
  "s": "Prefer a managed identity or workload identity federation so there is no secret to rotate. Otherwise add a new credential alongside the old one.",
  "tip": "`az ad app credential reset` removes existing credentials unless you use --append."
 },
 {
  "s": "Update the consumer through a secure store such as Key Vault. Never paste the value into a ticket or chat.",
  "tip": null
 },
 {
  "s": "Verify in service principal sign-in logs, then remove the old credential.",
  "tip": null
 }
]$json$::jsonb),
('a-consent','entra-apps','admin','Consent and API permission errors','AADSTS65001, 90094, insufficient privileges','ti-checklist',340,$json$[
 {
  "s": "Identify the app, publisher, and each requested permission, and whether it is delegated or application.",
  "tip": null
 },
 {
  "s": "Check publisher verification and business owner. Treat broad mail, file or directory permissions as high risk.",
  "tip": null
 },
 {
  "s": "Grant only the permissions needed. The role required to grant admin consent depends on the permissions requested.",
  "tip": null
 },
 {
  "s": "Configure the admin consent workflow so users can request approval.",
  "tip": null
 },
 {
  "s": "After consent, get a new token and check its scp (delegated) or roles (application) claim without sharing the token.",
  "tip": null
 }
]$json$::jsonb),
('a-scim','entra-apps','admin','User provisioning (SCIM / HR) failing','Quarantine, users not created or removed','ti-user-cog',350,$json$[
 {
  "s": "Open the enterprise app > Provisioning and check job status and any quarantine reason.",
  "tip": null
 },
 {
  "s": "Read Provisioning logs for the affected object, including skipped events.",
  "tip": null
 },
 {
  "s": "Use Provision on demand for one user to see matching, scoping filters and attribute mappings.",
  "tip": null
 },
 {
  "s": "Check assignment, scope, required attributes, matching attribute uniqueness and the target connection credentials.",
  "tip": null
 },
 {
  "s": "Fix, test on demand, then resume the job.",
  "tip": "Review the accidental deletion threshold before restarting a job that disables or deletes many users."
 }
]$json$::jsonb),
('a-device-join','entra-hybrid','admin','Device join, hybrid join or PRT problems','Compliance or SSO fails on Windows','ti-device-laptop',360,$json$[
 {
  "s": "On the device, as the affected user, run `dsregcmd /status`. Check AzureAdJoined, DomainJoined, AzureAdPrt and the diagnostic data. Redact IDs before sharing outside IT.",
  "tip": null
 },
 {
  "s": "Run the Microsoft Entra device registration troubleshooter and review Event Viewer > Applications and Services Logs > Microsoft > Windows > User Device Registration and AAD.",
  "tip": null
 },
 {
  "s": "For hybrid join, check the service connection point, line of sight to a domain controller, required endpoints and proxy settings for SYSTEM, and that the computer object is in sync scope.",
  "tip": null
 },
 {
  "s": "Check the device object in Entra (enabled, join type, duplicates) and its Intune compliance.",
  "tip": null
 },
 {
  "s": "Re-register only after identifying the cause.",
  "tip": "Before `dsregcmd /leave`, confirm you have local admin access and BitLocker recovery keys."
 }
]$json$::jsonb),
('a-sync','entra-hybrid','admin','Directory sync errors','Connect Sync or Cloud Sync not syncing','ti-refresh-alert',370,$json$[
 {
  "s": "Check Entra Connect Health and the sync status in the admin center. Identify whether you use Connect Sync or Cloud Sync.",
  "tip": null
 },
 {
  "s": "Connect Sync: run `Get-ADSyncScheduler` and check Synchronization Service Manager for export and import errors. Cloud Sync: check agent status and provisioning logs.",
  "tip": null
 },
 {
  "s": "Fix source data: duplicate proxyAddresses or UPN, invalid characters, and OU or group scoping.",
  "tip": null
 },
 {
  "s": "Connect Sync delta run: `Start-ADSyncSyncCycle -PolicyType Delta`.",
  "tip": null
 },
 {
  "s": "Check pending exports for unexpected deletions before enabling export. Do not disable the accidental delete protection without understanding why it fired.",
  "tip": null
 },
 {
  "s": "Check Microsoft's current Connect Sync to Cloud Sync guidance and your Message Center before planning upgrades.",
  "tip": null
 }
]$json$::jsonb),
('a-domain-services','entra-hybrid','admin','Entra Domain Services problems','Domain join, LDAP or sign-in failures','ti-sitemap',380,$json$[
 {
  "s": "Check the managed domain health page and resolve alerts first.",
  "tip": null
 },
 {
  "s": "Confirm the client VNet is peered or the same, and its DNS servers are the managed domain controller IPs.",
  "tip": null
 },
 {
  "s": "Check NSG rules on the managed domain subnet against the documented required rules.",
  "tip": null
 },
 {
  "s": "Cloud-only users must change their password after the service is enabled so the required hashes exist. Hybrid users need password hash sync configured for legacy hashes.",
  "tip": null
 },
 {
  "s": "For secure LDAP, check certificate validity, DNS name and restricted source IPs.",
  "tip": null
 }
]$json$::jsonb),
('a-pim','entra-governance','admin','PIM activation not working','Eligible role will not activate or take effect','ti-clock-shield',390,$json$[
 {
  "s": "Confirm the assignment is eligible, in its date window, and at the expected scope (Entra role, Azure resource, or group).",
  "tip": null
 },
 {
  "s": "Check activation requirements: MFA or authentication context, justification, ticket, approval and maximum duration.",
  "tip": null
 },
 {
  "s": "Review pending approvals and PIM audit history.",
  "tip": null
 },
 {
  "s": "After activation, sign out and in again or refresh the token. Propagation can take several minutes.",
  "tip": null
 },
 {
  "s": "Confirm the licence needed for PIM. Do not replace it with permanent privileged access as a workaround.",
  "tip": null
 }
]$json$::jsonb),
('a-governance','entra-governance','admin','Access packages, reviews and lifecycle workflows','Requests, assignments or automation stuck','ti-route',400,$json$[
 {
  "s": "Identify the feature and open its history: access package requests, access review results, or workflow run history.",
  "tip": null
 },
 {
  "s": "Check policy scope, approvers, expiry, and whether resources are in the catalog.",
  "tip": null
 },
 {
  "s": "For lifecycle workflows, verify trigger attributes such as employeeHireDate and employeeLeaveDateTime, the execution conditions and the schedule.",
  "tip": null
 },
 {
  "s": "Test one user (on demand for workflows) and inspect each task result.",
  "tip": null
 },
 {
  "s": "Verify that licensing covers the feature, and review auto-apply settings before removing access in bulk.",
  "tip": null
 }
]$json$::jsonb),
('a-gsa','entra-network','admin','Global Secure Access troubleshooting','Internet Access, Private Access, connectors','ti-route-off',410,$json$[
 {
  "s": "Check which traffic forwarding profiles are enabled and assigned to the user.",
  "tip": null
 },
 {
  "s": "On the client, run the client's health checks and review its forwarding profile and traffic capture.",
  "tip": null
 },
 {
  "s": "Private Access: confirm connector status is active, the connector group is assigned, and the connector can resolve and reach the target on its port.",
  "tip": null
 },
 {
  "s": "Check the app segment (FQDN or IP, protocol, port), user assignment, private DNS and Conditional Access.",
  "tip": null
 },
 {
  "s": "Review Global Secure Access traffic logs, change one thing, and retest with a pilot user.",
  "tip": null
 }
]$json$::jsonb),
('a-guests','entra-external','admin','Guest (B2B) and External ID sign-in','Invitations, cross-tenant access, customer apps','ti-user-plus',420,$json$[
 {
  "s": "First decide which scenario it is: B2B collaboration in a workforce tenant, an External ID external tenant for customers, or an existing Azure AD B2C tenant.",
  "tip": null
 },
 {
  "s": "For B2B, check that the guest object, redemption state and sign-in identity match.",
  "tip": null
 },
 {
  "s": "Check external collaboration settings and cross-tenant access settings in both tenants, including MFA and device trust.",
  "tip": null
 },
 {
  "s": "AADSTS90072 can mean the account is not in the resource tenant: invite it or sign in with the correct identity.",
  "tip": null
 },
 {
  "s": "For External ID, check the user flow, app association, identity providers and redirect URI. Azure AD B2C is no longer sold to new customers; check its current support timeline.",
  "tip": null
 }
]$json$::jsonb),
('a-verified-workload-agent','entra-external','admin','Verified ID, Workload ID and Agent ID','Credentials and non-human identities','ti-id-badge-2',430,$json$[
 {
  "s": "Identify the identity or credential type. These are separate services with separate logs.",
  "tip": null
 },
 {
  "s": "Verified ID: check the authority and linked domain status, the credential contract, the request callback and the signing Key Vault setup if your tenant uses advanced setup.",
  "tip": null
 },
 {
  "s": "Workload identity federation: issuer, subject and audience must match the token exactly.",
  "tip": null
 },
 {
  "s": "Check service principal sign-in logs, Conditional Access for workload identities and risk detections where licensed.",
  "tip": null
 },
 {
  "s": "Agent ID features change quickly. Confirm availability and steps in current Microsoft Learn documentation, and give each agent an owner and least privilege.",
  "tip": null
 }
]$json$::jsonb),
('a-az-any','azure-manage','admin','Any Azure problem: first response','Use when no specific guide fits','ti-lifebuoy',440,$json$[
 {
  "s": "Record subscription, resource ID, region, UTC start time, exact error, correlation ID and what changed.",
  "tip": null
 },
 {
  "s": "Check Azure Service Health (your subscriptions) and the resource's Resource Health.",
  "tip": null
 },
 {
  "s": "Check the Activity log: `az monitor activity-log list --resource-group <rg> --offset 24h --output table`.",
  "tip": null
 },
 {
  "s": "Use the resource's Diagnose and solve problems page and Azure Advisor.",
  "tip": null
 },
 {
  "s": "Review metrics and logs. Compare with a healthy resource or time, and isolate identity, network, quota, policy, then application.",
  "tip": null
 },
 {
  "s": "If unresolved or production is down, open a support request at the right severity with the evidence. Support level depends on your plan.",
  "tip": null
 }
]$json$::jsonb),
('a-rbac','azure-manage','admin','Azure access denied (AuthorizationFailed)','RBAC and data plane permission errors','ti-lock-x',450,$json$[
 {
  "s": "Copy the denied action and scope from the error.",
  "tip": null
 },
 {
  "s": "List assignments: `az role assignment list --assignee <object-id> --scope <resource-id> --include-inherited --include-groups --output table`.",
  "tip": null
 },
 {
  "s": "Separate management plane from data plane. Owner or Contributor does not by itself grant Entra-authorised blob data access; use a data role such as Storage Blob Data Reader.",
  "tip": null
 },
 {
  "s": "Check deny assignments, role conditions, PIM eligibility and the current subscription (`az account show`).",
  "tip": null
 },
 {
  "s": "Assign the narrowest role at the narrowest scope, wait for propagation, refresh the token and retest.",
  "tip": null
 }
]$json$::jsonb),
('a-policy-quota','azure-manage','admin','Blocked by Azure Policy, lock or quota','RequestDisallowedByPolicy, QuotaExceeded','ti-barrier-block',460,$json$[
 {
  "s": "Read the full error to get the policy assignment, lock or quota name.",
  "tip": null
 },
 {
  "s": "For policy, inspect the assignment, effect and parameters: `az policy state list --resource-group <rg> --output table`.",
  "tip": null
 },
 {
  "s": "For locks: `az lock list --resource-group <rg> --output table`.",
  "tip": null
 },
 {
  "s": "For VM quota: `az vm list-usage --location <region> --output table`. A SkuNotAvailable error is a capacity or restriction issue, not necessarily quota.",
  "tip": null
 },
 {
  "s": "Comply with the policy or request a time-limited exemption, or request a quota increase. Do not remove locks or policies without the owner's approval.",
  "tip": null
 }
]$json$::jsonb),
('a-cost','azure-manage','admin','Unexpected Azure charges','Cost spike, billing or budget questions','ti-report-money',470,$json$[
 {
  "s": "Open Cost Management > Cost analysis and group by service, resource, meter and day.",
  "tip": null
 },
 {
  "s": "Compare with Activity log changes around the start of the spike.",
  "tip": null
 },
 {
  "s": "Check common sources: running or stopped-but-allocated VMs, unattached disks, public IPs, log ingestion, data transfer and autoscale.",
  "tip": null
 },
 {
  "s": "Look for unexpected regions or resources. If compromise is possible, treat it as a security incident.",
  "tip": null
 },
 {
  "s": "Create budgets and anomaly alerts. A budget alert alone does not stop spending.",
  "tip": null
 }
]$json$::jsonb),
('a-vm-connect','azure-compute','admin','Cannot RDP or SSH to a VM','Timeout, refused or authentication failure','ti-terminal-2',480,$json$[
 {
  "s": "Check power state, provisioning state and Resource Health: `az vm get-instance-view -g <rg> -n <vm> --query instanceView.statuses`.",
  "tip": null
 },
 {
  "s": "Test the NSG path: `az network watcher test-ip-flow --direction Inbound --protocol TCP --local <vm-ip>:3389 --remote <source-ip>:50000 -g <rg> --vm <vm>` (use port 22 for SSH).",
  "tip": null
 },
 {
  "s": "Check effective routes and NSG rules on the NIC, plus the guest firewall.",
  "tip": null
 },
 {
  "s": "Review Boot diagnostics and Serial Console.",
  "tip": null
 },
 {
  "s": "Use VM Run Command or the Connection troubleshoot tool to check the service and listening port.",
  "tip": null
 },
 {
  "s": "Prefer Azure Bastion or just-in-time access. Do not open 3389 or 22 to the whole internet.",
  "tip": "Redeploy and resize cause downtime, and temporary disk data can be lost."
 }
]$json$::jsonb),
('a-vm-boot-perf','azure-compute','admin','VM will not start or is slow','Boot, allocation and performance problems','ti-gauge',490,$json$[
 {
  "s": "Check Activity log for the exact failure, such as AllocationFailed or a provisioning error.",
  "tip": null
 },
 {
  "s": "Review the boot diagnostics screenshot and serial log.",
  "tip": null
 },
 {
  "s": "For slowness, check CPU, available memory, and disk IOPS and bandwidth consumed percentage against both VM and disk limits.",
  "tip": null
 },
 {
  "s": "For boot repair, snapshot the OS disk first, then use the az vm repair extension.",
  "tip": null
 },
 {
  "s": "Resize, deallocate or change disks in a maintenance window. Deallocating releases temporary disk data and any dynamic public IP.",
  "tip": null
 }
]$json$::jsonb),
('a-avd-admin','azure-compute','admin','Azure Virtual Desktop host pool issues','Hosts unavailable, FSLogix, black screen','ti-devices-pc',500,$json$[
 {
  "s": "Check session host status and health checks in the host pool.",
  "tip": null
 },
 {
  "s": "Review AVD Insights or the WVDConnections and WVDErrors tables in Log Analytics.",
  "tip": null
 },
 {
  "s": "Confirm user app group assignment, VM sign-in roles where required, and host join state.",
  "tip": null
 },
 {
  "s": "Check required outbound URLs, DNS, the AVD agent services and available sessions or scaling plan.",
  "tip": null
 },
 {
  "s": "For profile errors, check FSLogix logs, the file share permissions, identity authentication and free space.",
  "tip": null
 },
 {
  "s": "Drain a faulty host before restarting or replacing it.",
  "tip": null
 }
]$json$::jsonb),
('a-net-connect','azure-network','admin','Azure resources cannot connect','NSG, routing, DNS, firewall, peering','ti-topology-star-3',510,$json$[
 {
  "s": "Write down source, destination, protocol and port.",
  "tip": null
 },
 {
  "s": "Check DNS from the source (`Resolve-DnsName <name>` or `nslookup <name>`).",
  "tip": null
 },
 {
  "s": "Use Network Watcher Connection troubleshoot, IP flow verify and Next hop.",
  "tip": null
 },
 {
  "s": "Inspect effective routes and NSGs: `az network nic show-effective-route-table -g <rg> -n <nic>` and `az network nic list-effective-nsg -g <rg> -n <nic>`.",
  "tip": null
 },
 {
  "s": "Check peering state and forwarded traffic settings, return routes, and Azure Firewall or NVA logs.",
  "tip": null
 },
 {
  "s": "Make one narrow change, retest, and keep the previous rule for rollback.",
  "tip": null
 }
]$json$::jsonb),
('a-private-endpoint','azure-network','admin','Private endpoint resolves to public IP','Private Link and private DNS','ti-lock-share',520,$json$[
 {
  "s": "From the failing client, resolve the normal service FQDN. It should return the private endpoint IP.",
  "tip": null
 },
 {
  "s": "Check the private endpoint connection is Approved.",
  "tip": null
 },
 {
  "s": "Check the correct privatelink DNS zone, its A record and its VNet link.",
  "tip": null
 },
 {
  "s": "With custom or on-premises DNS, forward the public service zone through a resolver that can read Azure private DNS (for example Azure DNS Private Resolver).",
  "tip": null
 },
 {
  "s": "Test the port, then check service authorisation. DNS success does not prove access.",
  "tip": null
 }
]$json$::jsonb),
('a-outbound','azure-network','admin','New VM or subnet has no internet access','Private subnets and explicit outbound','ti-arrow-up-right-circle',530,$json$[
 {
  "s": "Check the subnet defaultOutboundAccess setting. For API versions released after 31 March 2026, subnets in new virtual networks are private by default. Existing virtual networks are not changed.",
  "tip": null
 },
 {
  "s": "Check effective routes for a firewall or NVA next hop, and NSG outbound rules.",
  "tip": null
 },
 {
  "s": "Add an explicit outbound method. NAT Gateway is recommended for most cases; alternatives are load balancer outbound rules, a Standard public IP, or a firewall with a user-defined route.",
  "tip": null
 },
 {
  "s": "If you change the subnet private setting, stop (deallocate) and start the VMs for it to take effect. Plan the downtime.",
  "tip": null
 },
 {
  "s": "Verify the egress IP and update partner allow lists.",
  "tip": null
 }
]$json$::jsonb),
('a-hybrid-net','azure-network','admin','VPN, ExpressRoute or load balancing down','Tunnels, BGP, gateways, 502 errors','ti-arrows-exchange',540,$json$[
 {
  "s": "Identify the failing component and check Service Health, Resource Health and metrics.",
  "tip": null
 },
 {
  "s": "VPN: check connection status, IKE logs, shared key match (compare securely), IPsec parameters, selectors and overlapping address space.",
  "tip": null
 },
 {
  "s": "ExpressRoute: check circuit provisioning, peering state, BGP routes and provider status.",
  "tip": null
 },
 {
  "s": "Application Gateway 502: check Backend health, probe path and host name, backend TLS certificate chain, NSG and routes.",
  "tip": null
 },
 {
  "s": "Load Balancer: check health probe status, backend pool, and NSG rules. Front Door: check origin health and host header.",
  "tip": null
 },
 {
  "s": "Resetting a gateway interrupts traffic. Capture diagnostics first.",
  "tip": null
 }
]$json$::jsonb),
('a-storage','azure-data','admin','Storage account 403 or connection errors','Blob, Files, SAS and firewall','ti-folder-x',550,$json$[
 {
  "s": "Record the storage error code and request ID.",
  "tip": null
 },
 {
  "s": "Identify the authorisation method: Entra ID, SAS or account key. Check whether shared key access is disabled.",
  "tip": null
 },
 {
  "s": "Check data plane roles, SAS expiry, start time, permissions, scope and signature.",
  "tip": null
 },
 {
  "s": "Check public network access, firewall rules, private endpoint DNS and required TLS version.",
  "tip": null
 },
 {
  "s": "For Azure Files over SMB, test `Test-NetConnection <account>.file.core.windows.net -Port 445` and check identity based authentication and NTFS permissions.",
  "tip": null
 },
 {
  "s": "Do not fix by enabling anonymous access or opening the firewall to all networks.",
  "tip": null
 }
]$json$::jsonb),
('a-sql-data','azure-data','admin','Database connection or performance problems','Azure SQL, Cosmos DB and other databases','ti-database-x',560,$json$[
 {
  "s": "Record the exact error number or status code and whether it is constant or intermittent.",
  "tip": null
 },
 {
  "s": "Azure SQL: check firewall or private endpoint, DNS, port reachability, Entra or SQL login, and database user mapping.",
  "tip": null
 },
 {
  "s": "Slowness: review CPU, IO, worker and connection limits, then Query Performance Insight or Query Store.",
  "tip": null
 },
 {
  "s": "Transient errors need retry logic with backoff. Cosmos DB 429 means throttling: check normalised RU consumption and partition key skew.",
  "tip": null
 },
 {
  "s": "Confirm a restore point before schema or data changes. Test scaling cost and impact.",
  "tip": null
 }
]$json$::jsonb),
('a-app-service','azure-apps','admin','App Service or Functions errors','500, 502, 503, startup and trigger failures','ti-world-x',570,$json$[
 {
  "s": "Use Diagnose and solve problems and check Resource Health.",
  "tip": null
 },
 {
  "s": "Stream logs with `az webapp log tail -g <rg> -n <app>`. For Functions, query Application Insights exceptions and traces.",
  "tip": null
 },
 {
  "s": "Check recent deployments, runtime version, startup command, app settings and Key Vault reference status.",
  "tip": null
 },
 {
  "s": "Check plan CPU, memory, instance count, health check, and outbound or VNet integration.",
  "tip": null
 },
 {
  "s": "For Functions, verify the host storage connection and trigger permissions.",
  "tip": null
 },
 {
  "s": "Roll back through a deployment slot or previous artifact where possible.",
  "tip": null
 }
]$json$::jsonb),
('a-integration','azure-apps','admin','API Management, Logic Apps and messaging','APIM, Service Bus, Event Hubs, Event Grid','ti-arrows-join',580,$json$[
 {
  "s": "Trace one failing transaction using its correlation ID and find the first failing hop.",
  "tip": null
 },
 {
  "s": "APIM: check gateway logs, subscription key use, policy errors, backend response and network.",
  "tip": null
 },
 {
  "s": "Logic Apps: inspect run history, connector authorisation, throttling and retry policy.",
  "tip": null
 },
 {
  "s": "Service Bus and Event Hubs: check data roles, namespace firewall, quotas, consumer lag and the dead-letter queue.",
  "tip": null
 },
 {
  "s": "Event Grid: check delivery metrics, filters, endpoint validation and dead-lettering. Reprocess only if the consumer is safe against duplicates.",
  "tip": null
 }
]$json$::jsonb),
('a-aks','azure-containers','admin','AKS workload not healthy','Pending, CrashLoopBackOff, ImagePullBackOff','ti-box-off',590,$json$[
 {
  "s": "Check `kubectl get pods -A`, then `kubectl describe pod <pod> -n <namespace>` and events.",
  "tip": null
 },
 {
  "s": "CrashLoopBackOff: `kubectl logs <pod> -n <namespace> --previous`, then probes, config and memory limits.",
  "tip": null
 },
 {
  "s": "ImagePullBackOff: check image name and tag, then `az aks check-acr -g <rg> -n <cluster> --acr <registry>.azurecr.io`.",
  "tip": null
 },
 {
  "s": "Pending: check requests against node capacity, taints, affinity, volumes, subnet IPs and VM quota.",
  "tip": null
 },
 {
  "s": "Check node status, supported Kubernetes version, and DNS or egress. Drain nodes only after checking disruption budgets.",
  "tip": null
 }
]$json$::jsonb),
('a-containerapps-acr','azure-containers','admin','Container Apps or Container Registry failures','Revision failed or image will not pull','ti-package-off',600,$json$[
 {
  "s": "Check the revision status and both system and console logs.",
  "tip": null
 },
 {
  "s": "Verify ingress target port, the listening address inside the container, probes, secrets and resources.",
  "tip": null
 },
 {
  "s": "Check registry health: `az acr check-health --name <registry> --yes` (needs a local Docker client for some checks).",
  "tip": null
 },
 {
  "s": "Prefer managed identity with a pull role over the admin user. Check registry firewall and private DNS.",
  "tip": null
 },
 {
  "s": "Shift traffic back to the last healthy revision if needed.",
  "tip": null
 }
]$json$::jsonb),
('a-keyvault','azure-security','admin','Key Vault access or certificate errors','403 Forbidden, expired secrets, recovery','ti-key-off',610,$json$[
 {
  "s": "Read the error detail to separate a firewall denial from a permission denial.",
  "tip": null
 },
 {
  "s": "Check the permission model: `az keyvault show -n <vault> --query properties.enableRbacAuthorization`. RBAC uses role assignments; the legacy model uses access policies.",
  "tip": null
 },
 {
  "s": "Give the calling identity only the needed data role. Confirm which managed identity the app actually uses.",
  "tip": null
 },
 {
  "s": "Check firewall, private endpoint DNS and secret or certificate enabled and expiry state.",
  "tip": null
 },
 {
  "s": "Deleted items may be recoverable under soft delete. Do not purge, and never paste secret values into tickets.",
  "tip": null
 }
]$json$::jsonb),
('a-defender-sentinel','azure-security','admin','Defender for Cloud and Sentinel','Alerts, recommendations, missing data','ti-radar',620,$json$[
 {
  "s": "For a security alert, assess severity and affected entities and follow incident response before changing evidence.",
  "tip": null
 },
 {
  "s": "For recommendations, check the affected resource, plan coverage and assessment freshness.",
  "tip": null
 },
 {
  "s": "For missing Sentinel data, check the connector, data collection rule, permissions and table ingestion with KQL.",
  "tip": null
 },
 {
  "s": "For analytics rules, check status, health, query results, lookback and schedule.",
  "tip": null
 },
 {
  "s": "Confirm the current portal and any migration timelines in Microsoft Learn. Do not suppress alerts without a documented reason and expiry.",
  "tip": null
 }
]$json$::jsonb),
('a-monitor','azure-ops','admin','Logs or alerts missing','Azure Monitor, Log Analytics, App Insights','ti-bell-off',630,$json$[
 {
  "s": "Check diagnostic settings or the data collection rule and its association, and agent health.",
  "tip": null
 },
 {
  "s": "Query the workspace: `Heartbeat | summarize LastSeen=max(TimeGenerated) by Computer`.",
  "tip": null
 },
 {
  "s": "Check the right table, workspace, time range, RBAC, daily cap and ingestion delay.",
  "tip": null
 },
 {
  "s": "For alerts, test the query or metric condition, then check alert history, action group and processing rules.",
  "tip": null
 },
 {
  "s": "Trigger a safe test and confirm the notification arrives.",
  "tip": null
 }
]$json$::jsonb),
('a-backup-dr','azure-ops','admin','Backup or Site Recovery failure','Failed jobs, restore and replication health','ti-database-export',640,$json$[
 {
  "s": "Open the failed job and record error code and details.",
  "tip": null
 },
 {
  "s": "Check VM agent and extension health, snapshot permissions, vault policy, network access and resource locks.",
  "tip": null
 },
 {
  "s": "For Site Recovery, check replication health, RPO, cache storage and required connectivity.",
  "tip": null
 },
 {
  "s": "Restore to an alternate location to verify before replacing anything.",
  "tip": "Do not delete recovery points or disable protection to clear an error."
 },
 {
  "s": "Use test failover on an isolated network. Production failover needs an approved runbook.",
  "tip": null
 }
]$json$::jsonb),
('a-deploy','azure-devops','admin','Deployment fails (ARM, Bicep, Terraform)','Template, provider, conflict and state errors','ti-rocket-off',650,$json$[
 {
  "s": "Find the innermost error: `az deployment operation group list -g <rg> -n <deployment> --query \"[?properties.provisioningState=='Failed']\"`.",
  "tip": null
 },
 {
  "s": "Common causes: provider not registered (`az provider register --namespace <namespace>`), policy, quota, name conflict, unsupported API version or region.",
  "tip": null
 },
 {
  "s": "Preview Bicep or ARM: `az deployment group what-if -g <rg> --template-file main.bicep`.",
  "tip": null
 },
 {
  "s": "Terraform: review `terraform plan`, provider versions, state lock and drift. Do not force unlock until no run is active.",
  "tip": null
 },
 {
  "s": "Stop if a plan or what-if shows an unexpected delete or replacement.",
  "tip": null
 }
]$json$::jsonb),
('a-cicd-cli','azure-devops','admin','Pipeline, CLI or PowerShell sign-in failures','GitHub Actions, Azure DevOps, automation','ti-terminal',660,$json$[
 {
  "s": "Confirm identity, tenant and subscription: `az account show` or `Get-AzContext`.",
  "tip": null
 },
 {
  "s": "Prefer workload identity federation. Check issuer, subject and audience match the pipeline.",
  "tip": null
 },
 {
  "s": "Check the identity's role at the target scope.",
  "tip": null
 },
 {
  "s": "Update old tooling. Move scripts off the retired AzureAD and MSOnline modules to Microsoft Graph or Entra PowerShell.",
  "tip": null
 },
 {
  "s": "Do not turn on verbose logging that prints tokens or secrets in shared pipeline logs.",
  "tip": null
 }
]$json$::jsonb),
('a-ai-analytics','azure-ai','admin','Azure AI and data pipeline errors','Model endpoints, 429s, Data Factory, analytics','ti-brain',670,$json$[
 {
  "s": "Identify the service, resource, region, operation and request ID.",
  "tip": null
 },
 {
  "s": "For 401 or 403, check the endpoint, token audience or key, data plane role and network rules.",
  "tip": null
 },
 {
  "s": "For 429, honour Retry-After, use backoff, and check quota and deployment capacity.",
  "tip": null
 },
 {
  "s": "For 404 on a model, verify the deployment name, region, API version and model retirement status.",
  "tip": null
 },
 {
  "s": "For pipelines, find the first failed activity and check integration runtime, linked service credentials, network and schema changes.",
  "tip": null
 }
]$json$::jsonb)
on conflict (id) do nothing;
