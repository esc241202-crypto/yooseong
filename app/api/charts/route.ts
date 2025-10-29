import { NextRequest, NextResponse } from 'next/server'
import sql from 'mssql'

const config = {
  server: process.env.SQLSERVER_SERVER!,
  database: process.env.SQLSERVER_DATABASE!,
  user: process.env.SQLSERVER_USER!,
  password: process.env.SQLSERVER_PASSWORD!,
  options: {
    encrypt: process.env.SQLSERVER_ENCRYPT === 'true',
    trustServerCertificate: true,
  },
}

export async function GET(request: NextRequest) {
  try {
    // 임시 목업 데이터 - 최근 7일간의 데이터
    const mockData = []
    const today = new Date()
    
    for (let i = 6; i >= 0; i--) {
      const date = new Date(today)
      date.setDate(date.getDate() - i)
      
      mockData.push({
        date: date.toISOString().split('T')[0],
        total_count: Math.floor(Math.random() * 20) + 50, // 50-70
        total_weight: Math.floor(Math.random() * 500) + 1000, // 1000-1500
        rework_count: Math.floor(Math.random() * 3) + 1, // 1-4
        rework_rate: Number((Math.random() * 2 + 3).toFixed(1)), // 3.0-5.0
        hourly_production: Number((Math.random() * 2 + 6).toFixed(1)) // 6.0-8.0
      })
    }
    
    return NextResponse.json(mockData)
  } catch (error) {
    console.error('Charts API error:', error)
    return NextResponse.json({ error: 'Failed to fetch chart data' }, { status: 500 })
  }
}