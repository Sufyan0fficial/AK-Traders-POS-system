import { z } from "zod";
import { crudRouter } from "./crud.js";
import { Store } from "../models/Store.js";
import { Warehouse } from "../models/Warehouse.js";
import { Category } from "../models/Category.js";
import { Brand } from "../models/Brand.js";
import { Unit } from "../models/Unit.js";

const oid = z.string().regex(/^[a-f\d]{24}$/i, "Invalid id");
const money = z.number().int().min(0);

export const storesRouter = crudRouter({
  model: Store, viewPerm: "products.view", managePerm: "stores.manage",
  createSchema: z.object({
    name: z.string().min(1), address: z.string().optional().default(""),
    phone: z.string().optional().default(""),
  }),
  updateSchema: z.object({
    name: z.string().min(1).optional(), address: z.string().optional(),
    phone: z.string().optional(),
  }),
});

export const warehousesRouter = crudRouter({
  model: Warehouse, viewPerm: "inventory.view", managePerm: "warehouses.manage",
  createSchema: z.object({
    name: z.string().min(1), address: z.string().optional().default(""),
    isDefault: z.boolean().optional().default(false),
  }),
  updateSchema: z.object({
    name: z.string().min(1).optional(), address: z.string().optional(),
    isDefault: z.boolean().optional(),
  }),
});

export const categoriesRouter = crudRouter({
  model: Category, viewPerm: "products.view", managePerm: "products.manage",
  createSchema: z.object({ name: z.string().min(1), parentId: oid.nullable().optional() }),
  updateSchema: z.object({ name: z.string().min(1).optional(), parentId: oid.nullable().optional() }),
});

export const brandsRouter = crudRouter({
  model: Brand, viewPerm: "products.view", managePerm: "products.manage",
  createSchema: z.object({ name: z.string().min(1) }),
  updateSchema: z.object({ name: z.string().min(1).optional() }),
});

export const unitsRouter = crudRouter({
  model: Unit, viewPerm: "products.view", managePerm: "products.manage",
  createSchema: z.object({
    name: z.string().min(1), shortName: z.string().optional().default(""),
    conversionFactor: z.number().positive().optional().default(1),
  }),
  updateSchema: z.object({
    name: z.string().min(1).optional(), shortName: z.string().optional(),
    conversionFactor: z.number().positive().optional(),
  }),
});
