"use client"

import { useState } from "react"
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card"
import { Button } from "@/components/ui/button"
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select"
import { Input } from "@/components/ui/input"
import { Calendar, Download, Search } from "lucide-react"
import { ImplementationChart } from "@/components/implementation-chart"
import { StatusChart } from "@/components/status-chart"
import { DataTable } from "@/components/data-table"

export default function Dashboard() {
  const [dateRange, setDateRange] = useState("2023-09-01 ~ 2023-09-26")
  const [searchTerm, setSearchTerm] = useState("")
  const [pageSize, setPageSize] = useState<number>(25)

  return (
    <div className="min-h-screen bg-background">
      {/* Header */}
      <header className="border-b border-border bg-card">
        <div className="container mx-auto px-6 py-4">
          <div className="flex items-center justify-between">
            <div>
              <h1 className="text-2xl font-bold text-foreground">유성케미칼</h1>
              <p className="text-sm text-muted-foreground">톤백계량 모니터링시스템</p>
            </div>

          </div>
        </div>
      </header>

      <div className="container mx-auto px-6 py-8 space-y-8">
        {/* Charts Section */}
        <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <ImplementationChart />
          <StatusChart />
        </div>

        {/* Data Table Section */}
        <Card>
          <CardHeader>
            <div className="flex items-center justify-between">
              <CardTitle>생산실적 현황</CardTitle>
              <div className="flex items-center gap-4">
                <div className="flex items-center gap-2">
                  <Search className="h-4 w-4 text-muted-foreground" />
                  <Input
                    placeholder="검색..."
                    value={searchTerm}
                    onChange={(e) => setSearchTerm(e.target.value)}
                    className="w-64"
                  />
                </div>
                {/* Page size selector */}
                <Select value={String(pageSize)} onValueChange={(v) => setPageSize(Number(v))}>
                  <SelectTrigger className="w-20">
                    <SelectValue />
                  </SelectTrigger>
                  <SelectContent>
                    <SelectItem value="10">10</SelectItem>
                    <SelectItem value="25">25</SelectItem>
                    <SelectItem value="50">50</SelectItem>
                  </SelectContent>
                </Select>
              </div>
            </div>
          </CardHeader>
          <CardContent>
            <DataTable searchTerm={searchTerm} pageSize={pageSize} />
          </CardContent>
        </Card>
      </div>
    </div>
  )
}
