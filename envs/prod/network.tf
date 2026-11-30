module "vpc" {

  #checkov:skip=CKV_TF_1:Module du registry Terraform, version contrainte (voir SECURITE.md)
  #checkov:skip=CKV2_AWS_12:SG par defaut gere et vide via le module (voir SECURITE.md)
  #checkov:skip=CKV_AWS_130:Pas de NAT Gateway, IP publique necessaire pour sortir sur Internet (voir SECURITE.md)
  
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.0"

  name = "novasphere-${var.environment}"
  cidr = "10.0.0.0/16"

  azs            = ["us-east-1a", "us-east-1b"]
  public_subnets = ["10.0.1.0/24", "10.0.2.0/24"]

  enable_nat_gateway      = false
  map_public_ip_on_launch = true

  manage_default_security_group  = true
  default_security_group_ingress = []
  default_security_group_egress  = []
}
