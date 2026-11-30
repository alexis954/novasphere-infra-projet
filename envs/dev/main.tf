data "aws_ami" "debian" {
  most_recent = true
  owners      = ["136693071363"]

  filter {
    name   = "name"
    values = ["debian-12-amd64-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

module "web" {
  #checkov:skip=CKV_TF_1:Module versionne par tag semver (voir SECURITE.md)
  source = "git::https://github.com/alexis954/novasphere-infra-module.git?ref=v1.1.1"

  environment           = var.environment
  vpc_id                = module.vpc.vpc_id
  subnet_ids            = module.vpc.public_subnets
  ami_id                = data.aws_ami.debian.id
  instance_type         = var.instance_type
  instance_profile_name = var.instance_profile_name

  depends_on = [aws_ssm_parameter.db_password]
}