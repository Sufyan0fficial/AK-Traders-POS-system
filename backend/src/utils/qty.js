import { z } from "zod";

// Accept both `qty` (canonical) and `quantity` (older app builds sent this,
// which caused checkout "Validation failed"). Output always has `qty`.
export const qtyField = {
  qty: z.number().positive().optional(),
  quantity: z.number().positive().optional(),
};
export function withQty(schema) {
  return schema
    .refine((v) => v.qty !== undefined || v.quantity !== undefined, {
      message: "qty is required", path: ["qty"],
    })
    .transform(({ quantity, ...rest }) => ({ ...rest, qty: rest.qty ?? quantity }));
}
