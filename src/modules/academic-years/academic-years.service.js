// academic-years service
const table = (db) => db.from("academic_years");
const columns = "academic_year_id, academic_year_name, start_date, end_date, status";

exports.list = (db, schoolId) =>
    table(db).select(columns).eq("tenant_id", schoolId).eq("is_deleted", false)
        .order("start_date", { ascending: false });

exports.create = (db, schoolId, userId, year) =>
    table(db).insert({ ...year, tenant_id: schoolId, created_by: userId })
        .select(columns).single();

exports.update = (db, schoolId, userId, id, year) =>
    table(db).update({ ...year, updated_by: userId })
        .eq("tenant_id", schoolId).eq("academic_year_id", id).eq("is_deleted", false)
        .select(columns).maybeSingle();