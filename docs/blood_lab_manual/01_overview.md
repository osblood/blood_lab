# Overview and Capabilities

**Blood Lab is the one command that installs our apps, starts them, and keeps them up to date.** It also looks after the code they are made from, the secrets they need, and the skills for coding agents. The program is called `hlab`.

> **Part of Hero OS.** [Hero OS](https://bloodos.twin.tf/hero-os/) is all our apps together: one place to work for people and agents, on a machine that is yours. `hlab` is one of them, and the one that you start with.

## Why we made it

Hero OS is many apps, each with its own repository. Without a tool you fetch each one, build it, put it in the right folder, start it, and remember which of them need which. Next week you do it again, because there is a new version. One is forgotten, and then something does not work and you do not know why.

We had a tool for this already: `lab`, written in Rust. It was sometimes too helpful. To ask for a service by its name also installed it, and to fetch new code also committed your own work. So in `hlab` **looking changes nothing**, and each step has to be asked for.

## What it does

```bash
hlab service workstation --download   # get the built apps of a workstation, and start them
hlab services                         # what runs
hlab install                          # the same set, built here from its code
hlab update                           # what was built here to the last version
```

| You can | With |
|---|---|
| install a set of apps, or one, and take them away again | `hlab install`, `hlab service NAME --download`, `hlab reset` |
| start and stop services, and read what they say | `hlab service NAME start`, `logs` |
| build and test an app from its code, and let an agent mend what does not build | `hlab build`, with `--repair` |
| hold an app at one version | `hlab keep` |
| fetch, commit and push many repositories, in the right order | `hlab repo` |
| keep secrets, without showing them on the screen | `hlab secrets` |
| give coding agents the skills for our tools, and start such an agent | `hlab skills`, `hlab agent` |

All of this is also in a window, with ten tabs. There are two: an app inside the Navigator, and `hlab_ui`, a window of its own.

<!-- mdbooklet:image width="100%" align="center" caption="Blood Lab inside the Navigator, on the tab Services: what runs, and the buttons to start and stop it." -->
![Blood Lab Services tab in hnav](./img/01_services.png)

<!-- mdbooklet:image width="100%" align="center" caption="The window hlab_ui, in light mode, with the same ten tabs." -->
![Blood Lab standalone native PoraUI window](./img/08_hlab_ui.png)

## How it fits together

<!-- mdbooklet:image width="100%" align="center" caption="Who uses hlab, what it works with, and where things are" -->
![You, hlab, the programs it works with, and your disk](svg/parts.svg)

1. In a terminal `hlab` does the work itself. The two windows ask the same program, which then runs as a service: start it with `hlab --start`.
2. `hproc` starts and watches all services. The manuals also call it by the name of its service, `hero_proc`. What takes long, such as a build, runs there as a **task**. It goes on when you close the window, and also when `hlab` itself is replaced.
3. Code comes from the Forge, our server for Git. Apps that are built already come from the build master, `builds.twin.tf`.
4. `hrouter` keeps the secrets, encrypted, and says who is calling.
5. Everything is in one folder, `~/hero`.

More in [Architecture](04_architecture.md).

## What makes it different

- **Looking changes nothing.** `hlab service NAME` shows a service, and does not install it. An option that it does not know is an error.
- **Nothing is committed unless you ask**, and a new repository is private until you say otherwise. What was public once cannot be taken back.
- **You can do it again.** `hlab install` does only what is missing or old. When nothing is, nothing happens.
- **You need no compiler.** On Linux with an Intel or AMD processor, and on a Mac with Apple silicon, `--download` gets apps that are built already.
- **It knows our apps, and only those.** For other software, use the package manager of your system. It has far more, and does that better.

## How far it is

- **It works:** installing, updating, services, builds, repositories, secrets and skills, from the terminal and from both windows.
- **It knows 22 apps.** The newest ones, such as `hmusic`, are not on its list yet. Install those with the line on [their own page](https://bloodos.twin.tf/apps/).
- **No ready apps for Linux on ARM.** There it builds everything from the code. A Mac with an Intel processor does not work: there is no Blood for it.
- **For Rust it needs the old `lab`.** When that is there, `hlab` hands over what only `lab` can do. See [Take the place of the Rust lab](04_architecture.md#take-the-place-of-the-rust-lab).
- **For a workstation, not for servers.** The sets of apps for servers are only in `lab`.

## Where to go

| You want to | Read |
|---|---|
| install it, and see it work in five minutes | [Getting started](02_getting_started.md) |
| know how to do one thing, in the window or with a command | [Daily workflows](03_daily_workflows.md) |
| know what is in each set of apps, and how it is made | [Architecture](04_architecture.md) |
| look up a command or an exit code | [CLI reference](05_cli_reference.md) |
| call it from your own program | the last chapter, with all schemas |
