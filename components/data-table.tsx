"use client"
import { Button } from "@/components/ui/button"
import { useState, useEffect } from "react"
import { ChevronUp, ChevronDown, ChevronsUpDown } from "lucide-react"

interface DataTableProps {
  searchTerm: string
  pageSize: number
}

interface ProductionEvent {
  event_id: string
  event_date: string
  lot_no: string
  weight_kg: number
  work_time_min: number
  rework_yn: string
  created_at: string
}

type SortField = 'event_date' | 'lot_no' | 'weight_kg' | 'rework_yn'
type SortDirection = 'asc' | 'desc' | null

export function DataTable({ searchTerm, pageSize }: DataTableProps) {
  const [data, setData] = useState<ProductionEvent[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [page, setPage] = useState(0)
  const [sortField, setSortField] = useState<SortField | null>(null)
  const [sortDirection, setSortDirection] = useState<SortDirection>(null)

  // 데이터 로드
  useEffect(() => {
    const fetchData = async () => {
      try {
        setLoading(true)
        setError(null)
        
        const params = new URLSearchParams({
          limit: (pageSize * 10).toString(), // 여러 페이지 분량 로드
          search: searchTerm
        })
        
        const response = await fetch(`/api/production?${params}`)
        if (!response.ok) {
          throw new Error(`HTTP error! status: ${response.status}`)
        }
        
        const result = await response.json()
        setData(result)
      } catch (err) {
        console.error('데이터 로드 실패:', err)
        setError(err instanceof Error ? err.message : '데이터 로드에 실패했습니다.')
      } finally {
        setLoading(false)
      }
    }

    fetchData()
  }, [searchTerm, pageSize])

  // 정렬 함수
  const handleSort = (field: SortField) => {
    if (sortField === field) {
      // 같은 필드 클릭 시: asc -> desc -> null 순환
      if (sortDirection === 'asc') {
        setSortDirection('desc')
      } else if (sortDirection === 'desc') {
        setSortDirection(null)
        setSortField(null)
      } else {
        setSortDirection('asc')
      }
    } else {
      // 다른 필드 클릭 시: 오름차순으로 시작
      setSortField(field)
      setSortDirection('asc')
    }
    setPage(0) // 정렬 시 첫 페이지로 이동
  }

  // 정렬 아이콘 렌더링
  const getSortIcon = (field: SortField) => {
    if (sortField !== field) {
      return <ChevronsUpDown className="h-4 w-4 text-muted-foreground" />
    }
    if (sortDirection === 'asc') {
      return <ChevronUp className="h-4 w-4 text-primary" />
    }
    if (sortDirection === 'desc') {
      return <ChevronDown className="h-4 w-4 text-primary" />
    }
    return <ChevronsUpDown className="h-4 w-4 text-muted-foreground" />
  }

  // 검색어로 필터링
  const filteredData = data.filter(item => {
    if (!searchTerm) return true
    const search = searchTerm.toLowerCase()
    return (
      item.event_id?.toLowerCase().includes(search) ||
      item.lot_no?.toLowerCase().includes(search)
    )
  })

  // 정렬 적용
  const sortedData = [...filteredData].sort((a, b) => {
    if (!sortField || !sortDirection) return 0

    let aValue: any = a[sortField]
    let bValue: any = b[sortField]

    // 날짜 정렬
    if (sortField === 'event_date') {
      aValue = new Date(aValue).getTime()
      bValue = new Date(bValue).getTime()
    }
    // 숫자 정렬
    else if (sortField === 'weight_kg') {
      aValue = Number(aValue) || 0
      bValue = Number(bValue) || 0
    }
    // 문자열 정렬
    else {
      aValue = String(aValue).toLowerCase()
      bValue = String(bValue).toLowerCase()
    }

    if (aValue < bValue) return sortDirection === 'asc' ? -1 : 1
    if (aValue > bValue) return sortDirection === 'asc' ? 1 : -1
    return 0
  })

  // 페이지네이션
  const start = page * pageSize
  const end = Math.min(start + pageSize, sortedData.length)
  const pageItems = sortedData.slice(start, end)
  const canPrev = page > 0
  const canNext = end < sortedData.length

  // 날짜 포맷팅 (타임존 변환 없이 날짜 부분만 추출)
  const formatDate = (dateStr: string) => {
    try {
      // ISO 날짜 문자열에서 날짜 부분만 추출 (YYYY-MM-DD)
      const datePart = dateStr.split('T')[0]
      const [year, month, day] = datePart.split('-')
      
      // 월 이름 배열
      const monthNames = ['1월', '2월', '3월', '4월', '5월', '6월', 
                         '7월', '8월', '9월', '10월', '11월', '12월']
      
      return `${year}년 ${monthNames[parseInt(month) - 1]} ${parseInt(day)}일`
    } catch {
      return dateStr
    }
  }

  // 시간 포맷팅 (타임존 변환 없이 원본 시간 사용)
  const formatDateTime = (dateStr: string) => {
    try {
      // ISO 날짜 문자열 파싱 (YYYY-MM-DDTHH:mm:ss.sssZ)
      const [datePart, timePart] = dateStr.split('T')
      const [year, month, day] = datePart.split('-')
      const [time] = timePart.split('.')
      const [hour, minute] = time.split(':')
      
      // 월 이름 배열
      const monthNames = ['1월', '2월', '3월', '4월', '5월', '6월', 
                         '7월', '8월', '9월', '10월', '11월', '12월']
      
      return `${year}년 ${monthNames[parseInt(month) - 1]} ${parseInt(day)}일 ${hour}:${minute}`
    } catch {
      return dateStr
    }
  }

  if (loading) {
    return (
      <div className="flex items-center justify-center py-8">
        <div className="text-sm text-muted-foreground">데이터를 불러오는 중...</div>
      </div>
    )
  }

  if (error) {
    return (
      <div className="flex items-center justify-center py-8">
        <div className="text-sm text-destructive">오류: {error}</div>
      </div>
    )
  }

  return (
    <div className="space-y-4">
      <div className="rounded-md border">
        <div className="overflow-x-auto">
          <table className="w-full">
            <thead>
              <tr className="border-b bg-muted/50">
                <th className="px-4 py-3 text-left text-sm font-medium text-muted-foreground">
                  <button
                    onClick={() => handleSort('event_date')}
                    className="flex items-center gap-1 hover:text-foreground transition-colors"
                  >
                    작업일
                    {getSortIcon('event_date')}
                  </button>
                </th>
                <th className="px-4 py-3 text-left text-sm font-medium text-muted-foreground">
                  <button
                    onClick={() => handleSort('lot_no')}
                    className="flex items-center gap-1 hover:text-foreground transition-colors"
                  >
                    로트번호
                    {getSortIcon('lot_no')}
                  </button>
                </th>
                <th className="px-4 py-3 text-right text-sm font-medium text-muted-foreground">
                  <button
                    onClick={() => handleSort('weight_kg')}
                    className="flex items-center gap-1 hover:text-foreground transition-colors ml-auto"
                  >
                    중량(kg)
                    {getSortIcon('weight_kg')}
                  </button>
                </th>
                <th className="px-4 py-3 text-center text-sm font-medium text-muted-foreground">
                  <button
                    onClick={() => handleSort('rework_yn')}
                    className="flex items-center gap-1 hover:text-foreground transition-colors mx-auto"
                  >
                    재작업여부
                    {getSortIcon('rework_yn')}
                  </button>
                </th>
              </tr>
            </thead>
            <tbody>
              {pageItems.length === 0 ? (
                <tr>
                  <td colSpan={4} className="px-4 py-8 text-center text-sm text-muted-foreground">
                    데이터가 없습니다.
                  </td>
                </tr>
              ) : (
                pageItems.map((item) => (
                  <tr key={item.event_id} className="border-b hover:bg-muted/50 transition-colors">
                    <td className="px-4 py-3 text-sm">{formatDate(item.event_date)}</td>
                    <td className="px-4 py-3 text-sm">{item.lot_no}</td>
                    <td className="px-4 py-3 text-sm text-right">{item.weight_kg?.toFixed(1) || '0.0'}</td>
                    <td className="px-4 py-3 text-sm text-center">
                      <span
                        className={`inline-flex items-center px-2 py-1 rounded-full text-xs font-medium ${
                          item.rework_yn === 'Y' 
                            ? "bg-orange-100 text-orange-800" 
                            : "bg-green-100 text-green-800"
                        }`}
                      >
                        {item.rework_yn === 'Y' ? '예' : '아니요'}
                      </span>
                    </td>
                  </tr>
                ))
              )}
              {/* 통계 행 */}
              {(() => {
                const totalRecords = sortedData.length
                const totalWeight = sortedData.reduce((sum, item) => sum + (item.weight_kg || 0), 0)
                const defectCount = sortedData.filter(item => item.rework_yn === 'Y').length
                const defectRate = totalRecords > 0 ? (defectCount / totalRecords * 100) : 0
                
                return (
                  <tr className="border-t-2 bg-muted/80 font-semibold">
                    <td className="px-4 py-4 text-sm">
                      <span className="text-muted-foreground">통계 (총 {totalRecords}건)</span>
                    </td>
                    <td className="px-4 py-4 text-sm">
                      <span className="text-primary">총 수량: {totalRecords.toLocaleString()}개</span>
                    </td>
                    <td className="px-4 py-4 text-sm text-right">
                      <span className="text-primary">{totalWeight.toFixed(1)}</span>
                    </td>
                    <td className="px-4 py-4 text-sm text-center">
                      <span className="text-destructive font-bold">{defectRate.toFixed(1)}%</span>
                    </td>
                  </tr>
                )
              })()}
            </tbody>
          </table>
        </div>
      </div>

      {/* 페이지네이션 */}
      <div className="flex items-center justify-between text-sm text-muted-foreground">
        <div>
          총 {sortedData.length}개 항목 중 {sortedData.length === 0 ? 0 : start + 1}-{end}개 표시
        </div>
        <div className="flex items-center gap-2">
          <Button 
            variant="outline" 
            size="sm" 
            onClick={() => setPage((p) => Math.max(0, p - 1))} 
            disabled={!canPrev}
          >
            이전
          </Button>
          <span className="px-2 py-1 text-xs">
            {page + 1} / {Math.ceil(sortedData.length / pageSize) || 1}
          </span>
          <Button 
            variant="outline" 
            size="sm" 
            onClick={() => setPage((p) => (canNext ? p + 1 : p))} 
            disabled={!canNext}
          >
            다음
          </Button>
        </div>
      </div>


    </div>
  )
}
