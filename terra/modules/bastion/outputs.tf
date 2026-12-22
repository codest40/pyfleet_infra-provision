
# =======================================================
# BASTION MODULE - OUTPUTS
# =======================================================

output "bastion_instance_id" {
  description = "ID of the bastion EC2 instance"
  value       = aws_instance.bastion.id
}

output "bastion_public_ip" {
  description = "Public IP address of the bastion"
  value       = aws_instance.bastion.public_ip
}

output "bastion_public_dns" {
  description = "Public DNS name of the bastion"
  value       = aws_instance.bastion.public_dns
}

output "bastion_sg_id" {
  description = "Security group ID of the bastion"
  value       = aws_security_group.bastion.id
}
