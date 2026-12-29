output "assignment_name" {
  description = "Name of the role assignment, derived from the event hub, the principal and the role"
  value       = local.assignment_name
}
