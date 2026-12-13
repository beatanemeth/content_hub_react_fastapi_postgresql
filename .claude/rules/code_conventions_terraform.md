---
paths:
  - 'terraform/**'
  - '.tflint.hcl'
---

# Rules: Terraform code conventions

These conventions apply to every Terraform file in this repository, for every cloud provider. The persona, the safety rules and the checks are in `engineer_cloud.md`. The arguments of one provider's resources are in the Terraform Registry, and the provider plan names the resources.

<br>

## Folders

```text
terraform/
└── <provider>/                          # one folder per cloud provider: gcp, aws
    ├── envs/
    │   └── <env>/                       # where and with which values
    │       ├── .terraform.lock.hcl      # committed
    │       ├── backend.hcl.example
    │       ├── backend.tf
    │       ├── main.tf
    │       ├── outputs.tf
    │       ├── terraform.tfvars.example
    │       ├── variables.tf
    │       └── versions.tf
    └── modules/
        └── content_hub/                 # what to build: the resources
            ├── registry.tf              # one file per concern: sql.tf, run.tf, ...
            ├── locals.tf                # name_prefix, used by every concern
            ├── outputs.tf
            ├── tests/
            │   ├── mocks/               # <terraform_provider>.tfmock.hcl, shared by every test file
            │   └── <concern>.tftest.hcl
            ├── variables.tf
            └── versions.tf
```

- **Resources** go in the module. **State, provider and values** go in the environment.
- **Two folders:** with one environment, a single folder would also work. Two folders allow a second environment without copying the resources; the price is that each value passes through one more file.
- **`<provider>`** is the cloud provider: `gcp` or `aws`. Each provider has its own state, lock file and module, because a module for one provider cannot run on another.
- **`<terraform_provider>`** is the name of the Terraform provider, such as `google` or `aws`.
- **`<env>`** is the name of the environment: `dev`, `staging`, `prod` or any other.

<br>

## Files

| File               | Holds                                                                                                             |
| ------------------ | ----------------------------------------------------------------------------------------------------------------- |
| **`versions.tf`**  | `terraform { required_version, required_providers }`; not `terraform.tf`                                          |
| **`backend.tf`**   | `terraform { backend "<type>" { ... } }`, with state locking; the environment only                                |
| **`main.tf`**      | In an environment: the `provider` block and the module call; `providers.tf` only for several providers or aliases |
| **`variables.tf`** | Every `variable`, alphabetical                                                                                    |
| **`outputs.tf`**   | Every `output`, alphabetical                                                                                      |
| **`<concern>.tf`** | The resources of one concern; no `main.tf` in a module unless shared resources need one                           |
| **`locals.tf`**    | Only when several files use the same `locals`, such as `name_prefix`; otherwise at the top of the file            |
| **`README.md`**    | In a module, only when it is useful: inputs, outputs, an example call                                             |

- **File names:** lowercase, words separated by underscores.
- **`.example` files:** copy each one without `.example` and fill in the values; never commit the copies. Terraform reads `terraform.tfvars` by itself, and `terraform init -backend-config=backend.hcl` reads the backend file.

<br>

## Names

| Name                                                 | Rule                                                  | Example                   |
| ---------------------------------------------------- | ----------------------------------------------------- | ------------------------- |
| **Resource name** (second label)                     | A noun, underscores, never the resource type again    | `app`, as in `<type>.app` |
| **Variable, output, module**                         | Nouns, underscores; the module folder and label match | `region`, `content_hub`   |
| **Cloud name** (the `name` or `identifier` argument) | The provider's naming rules; `<app>-<env>-` as prefix | `content-hub-dev-db`      |

For the **resource name** (second label), **name the role the resource plays, not what it is**:

- **Singular:** `web_server`, not `web_servers`.
- **Several of one type:** names that say the difference: `primary` and `read_replica`, not `db1` and `db2`.
- **The only one of its type in the module:** `main`, or a noun that says more, such as `app`.
- **No environment or region:** `web_server`, not `web_server_dev`; every environment uses the same module.
- **Renaming a deployed resource:** add a `moved` block; without it, Terraform destroys the resource and creates a new one.

The **cloud name** gets its prefix from one place, `locals.tf` in the module:

```hcl
# envs/dev/main.tf: the environment passes its own name
module "content_hub" {
  source = "../../modules/content_hub"

  environment = "dev"
}

# modules/content_hub/variables.tf
variable "environment" {
  type        = string
  description = "The environment, used in the cloud names, such as dev, staging or prod."
}

# modules/content_hub/locals.tf
locals {
  name_prefix = "content-hub-${var.environment}"
}

# modules/content_hub/registry.tf
resource "<registry_type>" "app" {
  name = "${local.name_prefix}-app" # content-hub-dev-app
  # ...
}
```

- **Every cloud name starts with `local.name_prefix`:** never write the app or the environment in a `name` by hand.
- **Set the prefix before the first `apply`:** for many resources, a new cloud name makes Terraform destroy the resource and create a new one.
- **A name the provider keeps after deletion:** some resources keep their name for a time after deletion, so a new resource cannot take it at once. The Registry page of the resource says so, and how to free the name.

<br>

## Order inside a block

```hcl
resource "<service_type>" "app" {
  count = 1                             # 1. count or for_each (only if needed)

  name     = "${local.name_prefix}-app" # 2. arguments, = aligned by terraform fmt
  location = var.region

  template { ... }                      # 3. nested blocks

  lifecycle { ... }                     # 4. lifecycle (only if needed)

  depends_on = [...]                    # 5. depends_on, last
}
```

- **Blank lines:** one between the groups.
- **Order in a `variable` block:** `type`, `description`, `default`, `sensitive`, `validation`.
- **Order in an `output` block:** `description`, `value`, `sensitive`.

<br>

## Code style

- **Use a reference instead of typing a name again:** `<type>.app.name`. Terraform then also knows which resource to create first.
- **Comments:** start with `#`, take one or two lines and say why, not what.
- **Formatting:** run `terraform fmt`; never align by hand.

<br>

## Variables and outputs

A **variable** is a value that goes in; an **output** is a value that comes out.

- **Describe all of them:** a variable has a `type` and a `description`; an output has a `description`.
- **Add a variable only for a value that changes** between environments or deployments, such as `environment` or `image_tag`. Write a fixed value directly in the module.
- **No `default` in a module:** if the environment forgets a value, Terraform stops with an error instead of using a hidden value. An environment can have defaults, such as `region`.
- **Add a `validation` block only when the `type` is not enough,** for example to reject an IP range that opens the database to everyone.
- **Repeat a module output in the environment** when you need to see it, such as the service URL. Terraform prints only the outputs of the environment, not those of its modules.

<br>

## Secrets

- **Never write a secret in a variable or a `.tfvars` file:** let Terraform generate it.
- **Keep it out of the state if you can:** use the ephemeral `random_password` with a write-only argument (Terraform 1.11 or newer), where the resource has one (an argument ending in `_wo`). Each one needs its `_version` argument; changing that number sends the new value.
- **Otherwise, protect the state:** the normal `random_password` resource saves the password there as readable text, so limit who can read the state.
- **Add `sensitive = true` to an output that holds a secret:** it hides the value in the terminal, but not in the state.

<br>

## Cloud resources

- **Destroyable:** no resource blocks `terraform destroy`. Turn off the arguments that protect a resource from deletion.
- **Least privilege:** grant a permission on the one resource that needs it, not on the whole account or project; for example, read access on the `DATABASE_URL` secret only. Use a wider scope only when the service grants its roles nowhere else.
- **Additive permissions:** use the resource that adds one member to a role. Never use the resource that replaces all the members of a role or of a policy: on a project or account, it would also remove the maintainer's own access.

<br>

## Versions

`versions.tf` sets a constraint for Terraform and for every provider:

| Where           | Constraint                 | Why                                                                 |
| --------------- | -------------------------- | ------------------------------------------------------------------- |
| **Environment** | `~>`, for example `~> 6.0` | It allows newer 6.x releases, but not 7.0, which can break the code |
| **Module**      | `>=`, for example `>= 6.0` | It sets only the minimum version; the environment decides the rest  |

- **Current versions:** take them from the Terraform Registry, not from memory.
- **The exact provider versions** are in the environment's `.terraform.lock.hcl`: commit this file.
- **Upgrade on purpose:** run `terraform init -upgrade`, review the change to the lock file and commit it.

<br>

## Tests

Test your own decisions, not Terraform itself:

- **Test:** the names built from `name_prefix`, the security rules (such as who can reach the database), the links between resources that could be swapped and the `validation` blocks.
- **Do not test** that an argument has the value typed in the same block: the test would only repeat the code.
- **Always use `mock_provider`:** without it, `terraform test` creates real resources, which can cost money.
- **Use `command = plan`.** Use `command = apply` only for a value that exists after creation, such as an ID; with `mock_provider`, it is a fake value.

```hcl
# modules/content_hub/tests/registry.tftest.hcl
mock_provider "<terraform_provider>" {
  source = "./tests/mocks"
}

variables {
  environment = "test"
}

run "names" {
  command = plan

  assert {
    condition     = <registry_type>.app.name == "content-hub-test-app"
    error_message = "The name must start with <app>-<env>-."
  }
}
```

Run the tests in the module folder:

```bash
terraform init -backend=false   # once: downloads the providers
terraform test
```

<br>

## TFLint

One `.tflint.hcl` in the repository root covers every Terraform folder:

| Block                                                                          | Setting                                      | Purpose                                                                       |
| ------------------------------------------------------------------------------ | -------------------------------------------- | ----------------------------------------------------------------------------- |
| `plugin "terraform"`                                                           | `preset = "recommended"`, a pinned `version` | The core Terraform rules                                                      |
| `plugin "<terraform_provider>"`                                                | A pinned `version`                           | The rules of one provider, without calls to its APIs: the checks stay offline |
| `rule "terraform_naming_convention"`                                           | `enabled = true`                             | Names are in `snake_case`; check the other rules for names by eye             |
| `rule "terraform_documented_variables"`, `rule "terraform_documented_outputs"` | `enabled = true`                             | Every variable and output has a `description`                                 |

```bash
tflint --init --config "$(pwd)/.tflint.hcl"        # once: installs the pinned plugins
tflint --recursive --config "$(pwd)/.tflint.hcl"   # full path: one config for every folder
```

- **The config by full path:** a relative `--config` path is looked up in each folder, not in the root.
