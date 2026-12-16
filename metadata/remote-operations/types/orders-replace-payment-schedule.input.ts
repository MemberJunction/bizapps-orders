/**
 * One order line an instalment bills, and how much of it (golive #505).
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface ReplacePaymentScheduleAllocation {
    /** A line of the same order. */
    OrderLineID: string;
    /** What the instalment bills of the line, tax and charges included; greater than zero, rounded to the cent. */
    Amount: number;
    /** The percent of the line the user entered, above 0 and up to 100. Kept for display; `Amount` is what is billed. */
    Percent?: number | null;
    /**
     * Optional invoice text for this allocated line on this instalment, up to 500 characters (golive #510).
     * Null or empty falls back to the order line's invoice text, then the product name.
     */
    InvoiceText?: string | null;
}

/**
 * One instalment as the caller wants it on the order.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface ReplacePaymentScheduleRow {
    /** Exactly `YYYY-MM-DD`; any other form is refused. */
    DueDate: string;
    /** A number greater than zero; rounded to the cent. */
    Amount: number;
    /** Up to 500 characters. An internal note; it is not printed on the invoice. */
    Description?: string | null;
    /**
     * What the instalment's invoice prints in place of "Installment 2 of 4", exactly as written, up to
     * 500 characters. Null or empty: the standard wording. Left out, the instalment keeps the text of the
     * not-yet-invoiced instalment that has the same due date and amount today, if there is one. Ignored
     * on an instalment already invoiced.
     */
    InvoiceText?: string | null;
    /**
     * The order lines this instalment bills, when the contract ties it to specific products. They must
     * add up to `Amount`. An empty list means the instalment bills what is left of the order's lines
     * pro rata. Left out, the instalment keeps the allocations of the not-yet-invoiced instalment that
     * has the same due date and amount today, if there is one. Ignored on an instalment already invoiced.
     */
    Allocations?: ReplacePaymentScheduleAllocation[] | null;
}

/**
 * Input for `Orders.ReplacePaymentSchedule`.
 *
 * `Rows` is the whole schedule the order should have, in any order. Instalments already invoiced must
 * be in the list unchanged (same due date and amount) and keep their numbers; the operation numbers
 * the remaining rows by due date, using the numbers those instalments do not hold. An empty list
 * removes the schedule, which bills the order as one instalment.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface OrdersReplacePaymentScheduleInput {
    OrderHeaderID: string;
    Rows: ReplacePaymentScheduleRow[];
    /** Check and report what the schedule would be, and write nothing. */
    Preview?: boolean;
}
