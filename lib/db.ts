import sql from "mssql"

function parseServer(serverEnv?: string) {
  const fallback = { host: serverEnv || "", port: undefined as number | undefined }
  if (!serverEnv) return fallback
  const trimmed = serverEnv.trim()
  
  // Handle SQL Server instance names (e.g., .\SQLEXPRESS, localhost\SQLEXPRESS)
  if (trimmed.includes("\\")) {
    return { host: trimmed, port: undefined }
  }
  
  if (trimmed.includes(",")) {
    const [host, portStr] = trimmed.split(",")
    const port = Number(portStr.trim())
    return { host: host.trim(), port: Number.isNaN(port) ? undefined : port }
  }
  return { host: trimmed, port: undefined }
}

const serverParsed = parseServer(process.env.SQLSERVER_SERVER)

const config: sql.config = {
  server: serverParsed.host,
  port: serverParsed.port,
  database: process.env.SQLSERVER_DATABASE!,
  user: process.env.SQLSERVER_USER,
  password: process.env.SQLSERVER_PASSWORD,
  options: {
    encrypt: process.env.SQLSERVER_ENCRYPT === "true",
    trustServerCertificate: process.env.SQLSERVER_ENCRYPT !== "true",
    enableArithAbort: true,
  },
  pool: { max: 10, min: 0, idleTimeoutMillis: 30000 },
}

let poolPromise: Promise<sql.ConnectionPool> | null = null

export async function getPool() {
  if (!poolPromise) {
    poolPromise = sql.connect(config)
  }
  return poolPromise
}