"use client"

import { useState, useEffect } from "react"
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card"
import { Button } from "@/components/ui/button"
import { BarChart, Bar, XAxis, YAxis, CartesianGrid, ResponsiveContainer, Legend, Cell } from "recharts"

interface ChartData {
  date: string
  total_count: number
  total_weight: number
  rework_count: number
  rework_rate: number
  hourly_production: number
}

export function ImplementationChart() {
  const [selectedPeriod, setSelectedPeriod] = useState<"all" | "recent">("recent")
  const [chartData, setChartData] = useState<ChartData[]>([])
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    fetchChartData()
  }, [])

  const fetchChartData = async () => {
    try {
      const response = await fetch('/api/charts')
      const data = await response.json()
      setChartData(data)
    } catch (error) {
      console.error('Failed to fetch chart data:', error)
    } finally {
      setLoading(false)
    }
  }

  // 데이터를 차트용으로 변환 (안전장치 추가)
  const transformedData = Array.isArray(chartData) ? chartData.map(item => ({
    date: new Date(item.date).toLocaleDateString('ko-KR', { month: '2-digit', day: '2-digit' }),
    production: item.hourly_production,
    period: "recent" as const
  })) : []

  const displayData = selectedPeriod === "all" 
    ? transformedData.slice(0, 14) // 최근 14일
    : transformedData.slice(0, 7)  // 최근 7일

  if (loading) {
    return (
      <Card>
        <CardHeader>
          <CardTitle>시간당 생산량 현황</CardTitle>
          <p className="text-sm text-muted-foreground">데이터를 불러오는 중...</p>
        </CardHeader>
        <CardContent>
          <div className="h-80 flex items-center justify-center">
            <div className="text-muted-foreground">로딩 중...</div>
          </div>
        </CardContent>
      </Card>
    )
  }

  return (
    <Card>
      <CardHeader>
        <div className="flex items-center justify-between">
          <div>
            <CardTitle>시간당 생산량 현황</CardTitle>
            <p className="text-sm text-muted-foreground">일별 시간당 생산량 추이 (개/시간)</p>
          </div>

        </div>
      </CardHeader>
      <CardContent>
        <div className="h-80">
          <ResponsiveContainer width="100%" height="100%">
            <BarChart data={displayData} margin={{ top: 20, right: 30, left: 20, bottom: 5 }}>
              <CartesianGrid strokeDasharray="3 3" className="stroke-muted" />
              <XAxis dataKey="date" className="text-xs fill-muted-foreground" tick={{ fontSize: 12 }} />
              <YAxis className="text-xs fill-muted-foreground" tick={{ fontSize: 12 }} />
              <Legend />
              <Bar dataKey="production" name="시간당 생산량" radius={[2, 2, 0, 0]} fill="#22c55e" />
            </BarChart>
          </ResponsiveContainer>
        </div>
      </CardContent>
    </Card>
  )
}

// Helper: generate weekday date strings between two dates (MM-DD)
function getWeekdayDates(monthStart = 6, dayStart = 23, monthEnd = 7, dayEnd = 4, year = 2025) {
  const dates: string[] = []
  const start = new Date(year, monthStart - 1, dayStart)
  const end = new Date(year, monthEnd - 1, dayEnd)
  for (let d = new Date(start); d <= end; d.setDate(d.getDate() + 1)) {
    const dow = d.getDay()
    if (dow === 0 || dow === 6) continue // skip weekends
    const mm = String(d.getMonth() + 1).padStart(2, "0")
    const dd = String(d.getDate()).padStart(2, "0")
    dates.push(`${mm}-${dd}`)
  }
  return dates
}

const rand = (min: number, max: number) => Number((min + Math.random() * (max - min)).toFixed(1))
const clamp = (v: number, min: number, max: number) => Math.max(min, Math.min(max, v))

// Build datasets
const beforeDates = getWeekdayDates(6, 23, 7, 4)
const beforeData = beforeDates.slice(0, 7).map((date) => ({
  date,
  production: rand(3.7, 4.3),
  period: "before" as const,
}))

// After period: use 9/22~10/02 weekdays and cap values at 7
const afterDates = getWeekdayDates(9, 22, 10, 2)
const afterData = afterDates.slice(0, 7).map((date) => ({
  date,
  production: clamp(rand(6.0, 7.2), 0, 7.0),
  period: "after" as const,
}))

const allData = [...beforeData, ...afterData]
