---
"@mj-biz-apps/orders-core-entities-server": patch
---

External-rail gateways (`DefaultBillComGateway`, `DefaultHubSpotPaymentsGateway`, and `ConnectorForCompanyIntegration`) now elevate to the server's system user (`UserCache.Instance.GetSystemUser()`) when reading `MJ: Company Integrations`, `MJ: Integrations`, and `MJ: Credentials` and when invoking external connectors. Non-admin Finance users who intentionally lack Read permission on `MJ: Credentials` can now run "Check for payments" (`Orders.PollExternalPayments`) and external invoicing operations (`Orders.IssueExternalInvoice`, `Orders.CancelExternalInvoice`, `Orders.AdoptExternalInvoice`) from the UI without exposing integration secrets. All Orders domain reads and writes continue to run as the signed-in caller.
