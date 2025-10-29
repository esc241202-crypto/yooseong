"use client"

import { useState, useEffect } from "react"
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card"
import { BarChart, Bar, XAxis, YAxis, CartesianGrid, ResponsiveContainer, Legend, ReferenceLine } from "recharts"

interface ChartData {
  date: string
  total_count: number
  total_weight: number
  rework_count: number
  rework_rate: number
  hourly_production: number
}

export function StatusChart() {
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
    rate: Number(item.rework_rate.toFixed(1)) // API에서 이미 백분율로 제공됨
  })).slice(0, 7) : [] // 최근 7일

  if (loading) {
    return (
      <Card>
        <CardHeader>
          <CardTitle>재작업률 현황</CardTitle>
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
        <CardTitle>재작업률 현황</CardTitle>
        <p className="text-sm text-muted-foreground">일별 재작업률 추이 (%)</p>
      </CardHeader>
      <CardContent>
        <div className="h-80">
          <ResponsiveContainer width="100%" height="100%">
            <BarChart data={transformedData} margin={{ top: 20, right: 30, left: 20, bottom: 5 }}>
              <CartesianGrid strokeDasharray="3 3" className="stroke-muted" />
              <XAxis dataKey="date" className="text-xs fill-muted-foreground" tick={{ fontSize: 12 }} />
              <YAxis 
                className="text-xs fill-muted-foreground" 
                tick={{ fontSize: 12 }} 
                domain={[0, 20]}
              />
              <Legend />
              <ReferenceLine y={10} stroke="#ef4444" strokeDasharray="5 5" strokeWidth={2} />
              <Bar dataKey="rate" name="재작업률 (%)" fill="#22c55e" radius={[2, 2, 0, 0]} />
            </BarChart>
          </ResponsiveContainer>
        </div>
      </CardContent>
    </Card>
  )
}
