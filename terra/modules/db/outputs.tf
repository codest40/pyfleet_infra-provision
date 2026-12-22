
# =======================================================
# DATABASE MODULE - OUTPUTS
# =======================================================

output "primary_db_endpoint" {
  description = "Endpoint of the primary PostgreSQL database"
  value       = aws_db_instance.primary.endpoint
}

output "primary_db_port" {
  description = "Port of the primary PostgreSQL database"
  value       = aws_db_instance.primary.port
}

output "replica_endpoints" {
  description = "Endpoints of the PostgreSQL read replicas"
  value       = [for r in aws_db_instance.replicas : r.endpoint]
}

output "db_security_group_id" {
  description = "Security group ID of the database"
  value       = aws_security_group.db_sg.id
}
