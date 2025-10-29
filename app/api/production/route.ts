import { NextResponse } from "next/server"
import sql from "mssql"
import { getPool } from "@/lib/db"

export async function GET(request: Request) {
  try {
    const { searchParams } = new URL(request.url)
    const limit = parseInt(searchParams.get('limit') || '100')
    const search = searchParams.get('search') || ''

    const pool = await getPool()
    
    // ProductionEvent 테이블에서 데이터 조회
    let query = `
      SELECT TOP (${limit}) 
        event_id,
        event_date,
        lot_no,
        weight_kg,
        work_time_min,
        rework_yn,
        created_at
      FROM dbo.ProductionEvent
    `
    
    if (search) {
      // lot_no나 event_id로 검색
      query += ` WHERE lot_no LIKE '%${search}%' OR CAST(event_id AS VARCHAR) LIKE '%${search}%'`
    }
    
    // 최신 데이터부터 정렬 (created_at 또는 event_date 기준)
    query += ` ORDER BY COALESCE(created_at, event_date) DESC`
    
    const result = await pool.request().query(query)
    
    return Response.json(result.recordset)
  } catch (error) {
    console.error('Database error:', error)
    return NextResponse.json({ error: 'Failed to fetch data', details: error.message }, { status: 500 })
  }
}