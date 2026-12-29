import { describe, expect, it } from 'vitest';
import {
    BuildDimensionDefaultRows,
    FilterDimensionValuesForCompany,
    IsMissingProductDimensionDefault,
} from '../product-dimensions.model';
import type { MJODimensionOption } from '../../data/orders-queries';

const E_PRODUCT = '10000000-0000-4000-8000-000000000001';
const E_CATEGORY = '10000000-0000-4000-8000-000000000002';
const E_COMPANY = '10000000-0000-4000-8000-000000000003';
const PROD_ID = '20000000-0000-4000-8000-000000000001';
const CAT_ID = '20000000-0000-4000-8000-000000000002';
const CO_ID = '20000000-0000-4000-8000-000000000003';

const DIM_PRODUCT = '30000000-0000-4000-8000-000000000001';
const DIM_VENTURE = '30000000-0000-4000-8000-000000000002';
const VAL_BCC_ADV = '40000000-0000-4000-8000-000000000001';
const VAL_BCC_OTHER = '40000000-0000-4000-8000-000000000002';
const VAL_VENTURE_BCC = '40000000-0000-4000-8000-000000000003';

const DIMENSIONS: MJODimensionOption[] = [
    {
        ID: DIM_PRODUCT,
        Code: 'PRODUCT',
        Name: 'Product',
        DisplayOrder: 1,
        Values: [
            { ID: VAL_BCC_ADV, Code: 'BCC-ADVISORY', Name: 'BCC Advisory' },
            { ID: VAL_BCC_OTHER, Code: 'SIDECAR-LH', Name: 'Sidecar Learning Hub' },
        ],
    },
    {
        ID: DIM_VENTURE,
        Code: 'VENTURE',
        Name: 'Venture',
        DisplayOrder: 2,
        Values: [{ ID: VAL_VENTURE_BCC, Code: 'BCC', Name: 'Blue Cypress Consulting' }],
    },
];

describe('product-dimensions.model (golive #568)', () => {
    it('lists direct defaults and fills uncovered axes with inherited category/company defaults', () => {
        const rows = BuildDimensionDefaultRows({
            AllDefaults: [
                { ID: 'd1', EntityID: E_PRODUCT, RecordID: PROD_ID, DimensionID: DIM_PRODUCT, DimensionValueID: VAL_BCC_ADV, Status: 'Active' },
                { ID: 'd2', EntityID: E_CATEGORY, RecordID: CAT_ID, DimensionID: DIM_PRODUCT, DimensionValueID: VAL_BCC_OTHER, Status: 'Active' },
                { ID: 'd3', EntityID: E_COMPANY, RecordID: CO_ID, DimensionID: DIM_VENTURE, DimensionValueID: VAL_VENTURE_BCC, Status: 'Active' },
            ],
            DirectTarget: { EntityID: E_PRODUCT, RecordID: PROD_ID },
            InheritedTargets: [
                { EntityID: E_CATEGORY, RecordID: CAT_ID, Source: 'Category' },
                { EntityID: E_COMPANY, RecordID: CO_ID, Source: 'Company' },
            ],
            Dimensions: DIMENSIONS,
            TodayIso: '2026-12-23',
        });

        expect(rows).toHaveLength(2);
        // Direct Product default overrides Category Product default.
        expect(rows[0]).toMatchObject({ DimensionCode: 'PRODUCT', DimensionValueCode: 'BCC-ADVISORY', Source: 'Direct', Inherited: false });
        // Venture default is inherited from Company.
        expect(rows[1]).toMatchObject({ DimensionCode: 'VENTURE', DimensionValueCode: 'BCC', Source: 'Company', Inherited: true });
    });

    it('filters value picker to values the company already books under, with showAll override', () => {
        const companyValues = new Set([VAL_BCC_ADV.toLowerCase()]);
        expect(FilterDimensionValuesForCompany(DIMENSIONS[0], companyValues, false).map((v) => v.Code)).toEqual(['BCC-ADVISORY']);
        expect(FilterDimensionValuesForCompany(DIMENSIONS[0], companyValues, true).map((v) => v.Code)).toEqual(['BCC-ADVISORY', 'SIDECAR-LH']);
    });

    it('warns when an active, sellable product has no Product dimension default', () => {
        const onlyVenture = BuildDimensionDefaultRows({
            AllDefaults: [
                { ID: 'd3', EntityID: E_COMPANY, RecordID: CO_ID, DimensionID: DIM_VENTURE, DimensionValueID: VAL_VENTURE_BCC, Status: 'Active' },
            ],
            DirectTarget: { EntityID: E_PRODUCT, RecordID: PROD_ID },
            InheritedTargets: [{ EntityID: E_COMPANY, RecordID: CO_ID, Source: 'Company' }],
            Dimensions: DIMENSIONS,
            TodayIso: '2026-12-23',
        });

        expect(IsMissingProductDimensionDefault(onlyVenture, 'Active', true)).toBe(true);
        expect(IsMissingProductDimensionDefault(onlyVenture, 'Draft', true)).toBe(false);
        expect(IsMissingProductDimensionDefault(onlyVenture, 'Active', false)).toBe(false);
    });
});
