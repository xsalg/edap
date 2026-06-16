const escapeCsvValue = (value) => {
  const text = value === null || value === undefined ? '' : String(value)
  if (/[",\r\n]/.test(text)) {
    return `"${text.replace(/"/g, '""')}"`
  }
  return text
}

export const exportCsv = (filename, columns, rows) => {
  const header = columns.map(column => escapeCsvValue(column.label)).join(',')
  const body = rows.map(row =>
    columns.map(column => {
      const value = column.formatter ? column.formatter(row) : row[column.prop]
      return escapeCsvValue(value)
    }).join(',')
  )

  const csv = `\ufeff${[header, ...body].join('\r\n')}`
  const blob = new Blob([csv], { type: 'text/csv;charset=utf-8;' })
  const url = URL.createObjectURL(blob)
  const link = document.createElement('a')
  link.href = url
  link.download = `${filename}.csv`
  document.body.appendChild(link)
  link.click()
  document.body.removeChild(link)
  URL.revokeObjectURL(url)
}
