# The one value the Jenkins stack needs that isn't committed. The runbook sets it through the
# environment variable TF_VAR_admin_cidr instead, so it never sits in a file. To use a file anyway,
# copy this one to terraform.tfvars, which Git ignores.
admin_cidr = "203.0.113.10/32" # your public IP followed by /32
