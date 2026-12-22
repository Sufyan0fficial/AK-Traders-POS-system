export function pageParams(req) {
  const page = Math.max(1, Number(req.query.page) || 1);
  const limit = Math.min(200, Math.max(1, Number(req.query.limit) || 50));
  return { page, limit, skip: (page - 1) * limit };
}
export async function paginate(query, countQuery, { page, limit }) {
  const [data, total] = await Promise.all([query, countQuery]);
  return { data, meta: { page, limit, total } };
}
