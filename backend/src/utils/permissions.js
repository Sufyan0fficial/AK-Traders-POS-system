// Permission catalogue + default role sets (docs/AUTHENTICATION_AND_RBAC.md)
export const PERMISSIONS = [
  "business.manage", "members.manage",
  "stores.manage", "warehouses.manage",
  "products.view", "products.manage",
  "inventory.view", "inventory.adjust",
  "sales.create", "sales.view",
  "payments.create",
  "customers.view", "customers.manage",
  "suppliers.view", "suppliers.manage",
  "purchases.view", "purchases.manage",
  "accounting.manage", "hrm.manage", "reports.view",
  "assets.manage", "warranty.view", "warranty.manage",
  "production.view", "production.manage", "notifications.view",
  "onlineStore.manage", "onlineOrders.view", "onlineOrders.manage", "ai.query",
];

export const ROLES = ["owner", "admin", "cashier", "staff"];

export const ROLE_PERMISSIONS = {
  owner: [...PERMISSIONS],
  // Admin: everything except business settings / member management
  admin: PERMISSIONS.filter((p) => !["business.manage", "members.manage"].includes(p)),
  cashier: [
    "products.view", "inventory.view",
    "sales.create", "sales.view", "payments.create",
    "customers.view", "customers.manage",
    "warranty.view", "notifications.view", "onlineOrders.view", "ai.query",
  ],
  staff: [
    "products.view", "inventory.view", "inventory.adjust",
    "customers.view", "suppliers.view", "purchases.view",
    "warranty.view", "production.view", "notifications.view",
  ],
};

export function permissionsForRole(role) {
  return [...(ROLE_PERMISSIONS[role] || [])];
}
