# to allow other modules to reference the VPC 
output "vpc_id" {
  value = aws_vpc.main.id

}
# To allow other modules to reference the subnets
output "private_subnet_id" {
  value = aws_subnet.private.id
}

output "public_subnet_id" {
  value = aws_subnet.public.id
}
