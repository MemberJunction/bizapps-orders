export interface OrdersRunStandingOrdersInput {
    /** Business day YYYY-MM-DD; defaults to today in the business time zone. */
    AsOfDate?: string;
    /** Report proposed orders without writing orders, fulfillments, or charging cards. */
    Preview?: boolean;
    /** Optional targeted standing order IDs (also bypasses the biweekly interval check). */
    StandingOrderIDs?: string[];
    /** Safety cap on orders placed per pass. */
    MaxCount?: number;
}
