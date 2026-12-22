import { Router } from "express";
import mongoose from "mongoose";
import { Sale } from "../models/Sale.js";
import { Product } from "../models/Product.js";
import { Customer } from "../models/Customer.js";
import { StockLevel } from "../models/StockLevel.js";
import { asyncHandler } from "../utils/asyncHandler.js";
import { requireAuth } from "../middleware/auth.js";
import { requireTenant } from "../middleware/tenant.js";
import { requirePermission } from "../middleware/rbac.js";

const router = Router();
router.use(requireAuth, requireTenant);

router.get("/dashboard", requirePermission("reports.view"), asyncHandler(async (req, res) => {
  const businessId = req.businessId;
  const startOfDay = new Date(); startOfDay.setHours(0, 0, 0, 0);
  const [todayAgg, dueAgg, productCount, customerCount, lowStock] = await Promise.all([
    Sale.aggregate([
      { $match: { businessId: new mongoose.Types.ObjectId(businessId), createdAt: { $gte: startOfDay } } },
      { $group: { _id: null, total: { $sum: "$total" }, count: { $sum: 1 } } },
    ]),
    Sale.aggregate([
      { $match: { businessId: new mongoose.Types.ObjectId(businessId), due: { $gt: 0 } } },
      { $group: { _id: null, total: { $sum: "$due" }, count: { $sum: 1 } } },
    ]),
    Product.countDocuments({ businessId, isActive: true }),
    Customer.countDocuments({ businessId, isActive: true }),
    StockLevel.countDocuments({ businessId, quantity: { $lte: 5 } }),
  ]);
  res.json({
    data: {
      todaySalesTotal: todayAgg[0]?.total || 0,
      todaySalesCount: todayAgg[0]?.count || 0,
      totalDue: dueAgg[0]?.total || 0,
      dueSalesCount: dueAgg[0]?.count || 0,
      productCount, customerCount, lowStockCount: lowStock,
    },
  });
}));

export default router;
