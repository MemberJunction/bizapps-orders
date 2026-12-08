import fs from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';

interface MetadataPrimaryKey {
  readonly ID: string;
}

interface EntityAccessPolicyFields {
  readonly EntityID: string;
  readonly Name: string;
  readonly Description?: string;
  readonly PolicyKind: 'Owner' | 'Company' | 'Organization' | 'TeamJoin' | 'ParentInherit' | 'CustomProjector';
  readonly SourceEntityID?: string;
  readonly TargetRecordField: string;
  readonly PrincipalSourceType?: string;
  readonly PrincipalIDField?: string;
  readonly ParentEntityField?: string;
  readonly ConditionRulesJSON?: string;
  readonly DefaultMaxVisibilityTier: number;
  readonly InheritUpHierarchy: boolean;
  readonly PropagatesToLinked: boolean;
  readonly CanRead: boolean;
  readonly CanUpdate: boolean;
  readonly CanDelete: boolean;
  readonly CanShare: boolean;
  readonly IsActive: boolean;
  readonly Sequence: number;
}

interface EntityAccessPolicyRecord {
  readonly fields: EntityAccessPolicyFields;
  readonly primaryKey: MetadataPrimaryKey;
}

interface RLSFilterFields {
  readonly Name: string;
  readonly Description?: string;
  readonly FilterText: string;
  readonly PlatformVariants: string;
}

interface RLSFilterRecord {
  readonly fields: RLSFilterFields;
  readonly primaryKey: MetadataPrimaryKey;
}

interface EntityPermissionFields {
  readonly EntityID: string;
  readonly RoleID: string;
  readonly Type?: string;
  readonly ReadRLSFilterID?: string;
}

interface EntityPermissionRecord {
  readonly fields: EntityPermissionFields;
  readonly primaryKey: MetadataPrimaryKey;
}

interface PlatformVariantsPayload {
  readonly FilterText?: {
    readonly postgresql?: string;
  };
  readonly _meta?: {
    readonly verified?: boolean;
    readonly templateHash?: string;
    readonly templateMarker?: string;
  };
}

const REPO_ROOT = path.resolve(__dirname, '../../../..');
const POLICIES_PATH = path.join(REPO_ROOT, 'metadata/entity-access-policies/.record-access-policies.json');
const FILTERS_PATH = path.join(REPO_ROOT, 'metadata/row-level-security-filters/.record-access-rls-filters.json');
const PERMS_PATH = path.join(REPO_ROOT, 'metadata/entity-permissions/.record-access-entity-permissions.json');
const SS_MIGRATION_PATH = path.join(REPO_ROOT, 'migrations/V202612081400__v6.3.x__RecordAccess_Slice7_Orders.sql');
const PG_MIGRATION_PATH = path.join(REPO_ROOT, 'migrations-pg/V202612081400__v6.3.x__RecordAccess_Slice7_Orders.pg.sql');

const EXPECTED_RECORD_GRANT_ENTITIES: readonly string[] = [
  "MJ_BizApps_Orders: Product Categories",
  "MJ_BizApps_Orders: Products",
  "MJ_BizApps_Orders: Order Headers",
  "MJ_BizApps_Orders: Order Lines",
  "MJ_BizApps_Orders: Order Header Payment Schedules",
  "MJ_BizApps_Orders: Payment Details",
  "MJ_BizApps_Orders: Payment Providers",
  "MJ_BizApps_Orders: Payment Headers",
  "MJ_BizApps_Orders: Subscriptions",
  "MJ_BizApps_Orders: Stored Value Accounts",
  "MJ_BizApps_Orders: External Invoices",
  "MJ_BizApps_Orders: Checkout Widgets",
  "MJ_BizApps_Orders: Subscription Families",
  "MJ_BizApps_Orders: Referral Programs",
  "MJ_BizApps_Orders: Order Company Policies",
  "MJ_BizApps_Orders: Sales Authorities",
  "MJ_BizApps_Orders: Promotions",
  "MJ_BizApps_Orders: Customer Payment Terms",
  "MJ_BizApps_Orders: Customer Tax Exemptions",
  "MJ_BizApps_Orders: Price List Assignments",
  "MJ_BizApps_Orders: Payment Intents",
  "MJ_BizApps_Orders: Payment Lines",
  "MJ_BizApps_Orders: Order Adjustments",
  "MJ_BizApps_Orders: Order Charges",
  "MJ_BizApps_Orders: Order Checkout Answers",
  "MJ_BizApps_Orders: Entitlement Access Overrides",
  "MJ_BizApps_Orders: Order Concessions",
  "MJ_BizApps_Orders: Outbound Events",
  "MJ_BizApps_Orders: Event Order Lines",
  "MJ_BizApps_Orders: Order Line Dimensions",
  "MJ_BizApps_Orders: Order Line Price Components",
  "MJ_BizApps_Orders: Order Line Progress Measurements",
  "MJ_BizApps_Orders: Order Line Choices",
  "MJ_BizApps_Orders: Order Adjustment Allocations",
  "MJ_BizApps_Orders: Order Charge Allocations",
  "MJ_BizApps_Orders: Instalment Line Billings",
  "MJ_BizApps_Orders: Instalment Line Allocations",
  "MJ_BizApps_Orders: Entitlement Grants",
  "MJ_BizApps_Orders: Refund Requests",
  "MJ_BizApps_Orders: External Customers",
  "MJ_BizApps_Orders: External Payments",
  "MJ_BizApps_Orders: Payment Provider Sync States",
  "MJ_BizApps_Orders: Payment Webhook Deliveries",
  "MJ_BizApps_Orders: Payment Provider Prices",
  "MJ_BizApps_Orders: Customer Payment Methods",
  "MJ_BizApps_Orders: Subscription Terms",
  "MJ_BizApps_Orders: Subscription Events",
  "MJ_BizApps_Orders: Stored Value Transactions",
  "MJ_BizApps_Orders: Checkout Widget Distributions",
  "MJ_BizApps_Orders: Checkout Sessions",
  "MJ_BizApps_Orders: Sales Authority Mix Tiers",
  "MJ_BizApps_Orders: Promotion Targets",
  "MJ_BizApps_Orders: Promotion Codes",
  "MJ_BizApps_Orders: Product Bundle Items",
  "MJ_BizApps_Orders: Product Entitlements",
  "MJ_BizApps_Orders: Event Products",
  "MJ_BizApps_Orders: Product Prices",
  "MJ_BizApps_Orders: Checkout Session Steps",
  "MJ_BizApps_Orders: Outbound Deliveries"
];
const EXPECTED_CATALOG_TABLES: readonly string[] = [
  "SubscriptionType",
  "RevenueRecognitionType",
  "ProductType",
  "PaymentTermsType",
  "PaymentType",
  "PaymentProviderType",
  "PromotionType",
  "ChargeType",
  "PriceList",
  "PriceTier",
  "SalesRule",
  "DimensionDefault",
  "OrderSequence",
  "PaymentSequence",
  "SubscriptionSequence"
];
const EXPECTED_COMPUTED_UUID_COLUMNS: readonly string[] = [
  "SourceRecordUUID",
  "SourceRecordUUID"
];

const UUID_REGEX = /^[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}$/i;
const VALID_POLICY_KINDS = new Set(['Owner', 'Company', 'Organization', 'TeamJoin', 'ParentInherit', 'CustomProjector']);
const VALID_PRINCIPAL_TYPES = new Set([
  'User',
  'Role',
  'Employee',
  'Person',
  'Company',
  'Organization',
  'Space',
  'Committee',
  'OrgSeat',
  'Queue',
  'Forum',
  'Public',
]);
const VALID_CONDITION_OPS = new Set(['=', '<>', 'IN', 'NOT IN', 'IS NULL', 'IS NOT NULL']);

function readJson<T>(filePath: string): T {
  return JSON.parse(fs.readFileSync(filePath, 'utf8')) as T;
}

describe('bizapps-orders — Record Access Slice 7A', () => {
  const policies = readJson<EntityAccessPolicyRecord[]>(POLICIES_PATH);
  const filters = readJson<RLSFilterRecord[]>(FILTERS_PATH);
  const permissions = readJson<EntityPermissionRecord[]>(PERMS_PATH);
  const ssSql = fs.readFileSync(SS_MIGRATION_PATH, 'utf8');
  const pgSql = fs.readFileSync(PG_MIGRATION_PATH, 'utf8');

  it('declares valid, zero-free-SQL EntityAccessPolicy metadata for every scoped entity', () => {
    expect(policies.length).toBeGreaterThanOrEqual(EXPECTED_RECORD_GRANT_ENTITIES.length);
    const seenIds = new Set<string>();
    const coveredEntities = new Set<string>();

    for (const rec of policies) {
      expect(UUID_REGEX.test(rec.primaryKey.ID)).toBe(true);
      const idLower = rec.primaryKey.ID.toLowerCase();
      expect(seenIds.has(idLower)).toBe(false);
      seenIds.add(idLower);

      const f = rec.fields;
      expect(f.EntityID.startsWith('@lookup:MJ: Entities.Name=')).toBe(true);
      coveredEntities.add(f.EntityID.slice('@lookup:MJ: Entities.Name='.length));
      expect(VALID_POLICY_KINDS.has(f.PolicyKind)).toBe(true);
      expect([0, 1, 2, 3]).toContain(f.DefaultMaxVisibilityTier);
      expect(f.CanRead || f.CanUpdate || f.CanDelete || f.CanShare).toBe(true);
      expect(f.IsActive).toBe(true);
      expect('ConditionSQL' in f).toBe(false);

      if (f.PolicyKind === 'ParentInherit') {
        expect(typeof f.ParentEntityField).toBe('string');
        expect(f.ParentEntityField!.length).toBeGreaterThan(0);
        expect(f.PrincipalIDField).toBeUndefined();
      } else if (f.PolicyKind !== 'CustomProjector') {
        expect(f.PrincipalSourceType).toBeDefined();
        expect(VALID_PRINCIPAL_TYPES.has(f.PrincipalSourceType!)).toBe(true);
        if (f.PrincipalSourceType === 'Public') {
          expect(f.PrincipalIDField).toBeUndefined();
        } else {
          expect(typeof f.PrincipalIDField).toBe('string');
          expect(f.PrincipalIDField!.length).toBeGreaterThan(0);
        }
      }

      if (f.ConditionRulesJSON) {
        const parsed = JSON.parse(f.ConditionRulesJSON) as Array<{ Field?: unknown; Op?: unknown }>;
        expect(Array.isArray(parsed)).toBe(true);
        for (const rule of parsed) {
          expect(typeof rule.Field).toBe('string');
          expect(VALID_CONDITION_OPS.has(String(rule.Op))).toBe(true);
        }
      }
    }

    for (const entityName of EXPECTED_RECORD_GRANT_ENTITIES) {
      expect(coveredEntities.has(entityName)).toBe(true);
    }
    expect(EXPECTED_CATALOG_TABLES.length).toBeGreaterThan(0);
  });

  it('ships dual-dialect Native RLS filters with anonymous broadcast guards and UI permission bindings', () => {
    expect(filters.length).toBe(EXPECTED_RECORD_GRANT_ENTITIES.length);
    expect(permissions.length).toBe(EXPECTED_RECORD_GRANT_ENTITIES.length);

    const filterNames = new Set<string>();
    let templateHashCount = 0;

    for (const rec of filters) {
      expect(UUID_REGEX.test(rec.primaryKey.ID)).toBe(true);
      filterNames.add(rec.fields.Name);
      expect(rec.fields.FilterText).toContain('[RecordAccessGrant]');
      expect(rec.fields.FilterText).toContain('[vwUserEffectivePrincipals]');
      expect(rec.fields.FilterText).toContain("'{{UserID}}'");
      expect(rec.fields.FilterText).toContain("'{{IsAnonymous}}' <> '1'");
      expect(rec.fields.FilterText).toContain('273910DF-28F1-45C1-A8F8-6E9AD8E5F008');
      expect(rec.fields.FilterText).not.toContain('vwPersonReportingChain');

      const pv = JSON.parse(rec.fields.PlatformVariants) as PlatformVariantsPayload;
      expect(pv._meta?.verified).toBe(true);
      const pgFilter = pv.FilterText?.postgresql ?? '';
      expect(pgFilter).toContain('"RecordAccessGrant"');
      expect(pgFilter).toContain('"vwUserEffectivePrincipals"');
      expect(pgFilter).toContain("'{{UserID}}'");
      expect(pgFilter).toContain("'{{IsAnonymous}}' <> '1'");
      expect(pgFilter).toContain('273910DF-28F1-45C1-A8F8-6E9AD8E5F008');
      if (pv._meta?.templateHash) {
        expect(/^[a-f0-9]{64}$/i.test(pv._meta.templateHash)).toBe(true);
        templateHashCount++;
      }
    }

    expect(templateHashCount).toBe(0);

    for (const perm of permissions) {
      expect(perm.fields.RoleID).toBe('@lookup:MJ: Roles.Name=UI');
      expect(perm.fields.ReadRLSFilterID?.startsWith('@lookup:MJ: Row Level Security Filters.Name=')).toBe(true);
      const refName = perm.fields.ReadRLSFilterID!.slice('@lookup:MJ: Row Level Security Filters.Name='.length);
      expect(filterNames.has(refName)).toBe(true);
    }
  });

  it('maintains strict SQL Server and PostgreSQL migration parity with atomic backfill-before-flip and zero LegacyRowFilter', () => {
    expect(ssSql).not.toContain("RecordAccessModel] = N'LegacyRowFilter'");
    expect(pgSql).not.toContain('"RecordAccessModel" = \'LegacyRowFilter\'');

    // Atomic transaction boundaries and backfill-before-flip order on both engines
    const ssTxnStart = ssSql.indexOf('BEGIN TRANSACTION;');
    const ssBackfill = ssSql.indexOf('INSERT INTO [${mjSchema}].[RecordAccessGrant]', ssTxnStart);
    const ssFlip = ssSql.indexOf("SET [RecordAccessModel] = N'RecordGrant'", ssTxnStart);
    const ssCommit = ssSql.indexOf('COMMIT TRANSACTION;', ssTxnStart);
    expect(ssTxnStart).toBeGreaterThan(-1);
    expect(ssBackfill).toBeGreaterThan(ssTxnStart);
    expect(ssFlip).toBeGreaterThan(ssBackfill);
    expect(ssCommit).toBeGreaterThan(ssFlip);

    const pgTxnStart = pgSql.indexOf('\nBEGIN;');
    const pgBackfill = pgSql.indexOf('INSERT INTO __mj."RecordAccessGrant"', pgTxnStart);
    const pgFlip = pgSql.indexOf(`SET "RecordAccessModel" = 'RecordGrant'`, pgTxnStart);
    const pgCommit = pgSql.indexOf('COMMIT;', pgTxnStart);
    expect(pgTxnStart).toBeGreaterThan(-1);
    expect(pgBackfill).toBeGreaterThan(pgTxnStart);
    expect(pgFlip).toBeGreaterThan(pgBackfill);
    expect(pgCommit).toBeGreaterThan(pgFlip);

    // Every policy ID and filter ID is present in BOTH migrations
    for (const p of policies) {
      expect(ssSql).toContain(p.primaryKey.ID);
      expect(pgSql).toContain(p.primaryKey.ID);
    }
    for (const f of filters) {
      expect(ssSql).toContain(f.primaryKey.ID);
      expect(pgSql).toContain(f.primaryKey.ID);
    }

    // Computed UUID columns present on both engines where applicable
    for (const col of EXPECTED_COMPUTED_UUID_COLUMNS) {
      expect(ssSql).toContain(`[${col}]`);
      expect(ssSql).toContain('PERSISTED');
      expect(pgSql).toContain(`"${col}"`);
      expect(pgSql).toContain('GENERATED ALWAYS AS');
      expect(pgSql).toContain('STORED');
    }

    if (0 > 0) {
      expect(ssSql).toContain('SET [HasContainmentClosure] = 1');
      expect(pgSql).toContain('SET "HasContainmentClosure" = TRUE');
      expect(ssSql).toContain('RecordHierarchyClosure');
      expect(pgSql).toContain('RecordHierarchyClosure');
    }

    // Least-privilege trigger execution contexts on both engines
    expect(ssSql).toContain("WITH EXECUTE AS N'mj_rls_trigger_exec'");
    expect(pgSql).toContain('SECURITY DEFINER');
    expect(pgSql).toContain('mj_rls_bypass');
  });
});
