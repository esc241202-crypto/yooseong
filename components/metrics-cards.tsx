import { Card, CardContent } from "@/components/ui/card"
import { Badge } from "@/components/ui/badge"
import { TrendingUp, TrendingDown, Activity } from "lucide-react"

export function MetricsCards() {
  const metrics = [
    {
      title: "총 생산량",
      value: "20.4톤",
      subtitle: "누적 생산량",
      icon: Activity,
      trend: "up",
      trendValue: "+15%",
      color: "text-primary",
    },
    {
      title: "평균 불량률",
      value: "5.0%",
      subtitle: "시스템 도입 후",
      icon: TrendingDown,
      trend: "down",
      trendValue: "-50%",
      color: "text-success",
    },
    {
      title: "시간당 생산량",
      value: "6.7개",
      subtitle: "최근 평균",
      icon: TrendingUp,
      trend: "up",
      trendValue: "+56%",
      color: "text-primary",
    },
  ]

  return (
    <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
      {metrics.map((metric, index) => {
        const Icon = metric.icon
        return (
          <Card key={index} className="relative overflow-hidden">
            <CardContent className="p-6">
              <div className="flex items-center justify-between">
                <div className="space-y-2">
                  <p className="text-sm font-medium text-muted-foreground">{metric.title}</p>
                  <p className={`text-3xl font-bold ${metric.color}`}>{metric.value}</p>
                  <p className="text-xs text-muted-foreground">{metric.subtitle}</p>
                </div>
                <div className="flex flex-col items-end gap-2">
                  <Icon className={`h-8 w-8 ${metric.color} opacity-60`} />
                  <Badge variant={metric.trend === "up" ? "default" : "destructive"} className="text-xs">
                    {metric.trend === "up" ? (
                      <TrendingUp className="h-3 w-3 mr-1" />
                    ) : (
                      <TrendingDown className="h-3 w-3 mr-1" />
                    )}
                    {metric.trendValue}
                  </Badge>
                </div>
              </div>
            </CardContent>
          </Card>
        )
      })}
    </div>
  )
}
