# Run a Brave browser instance inside a Bubblewrap (bwrap) sandbox.

**Step 1:** Make the scripts executable and test one instance:  
```
sudo apt install bubblewrap
chmod +x ./*.sh
./brave-bwrap.sh example
```
Launch five (or more) at once  
```
./launch-brave-all.sh alpha beta gamma
```
Instances started this way are fully detached: they keep running after `launch-brave-all.sh` exits and survive closing the terminal. If you ever want the opposite behaviour — a sandbox that dies when the process that launched it exits — set `BRAVE_DIE_WITH_PARENT=1` for a direct `./brave-bwrap.sh` launch. Never set it for `launch-brave-all.sh`, which exits right after starting the instances.

**Step 2:** Create a config file for the instance is failed:  
```
# Save as ~/brave-instances/example.conf
# Sourced by brave-bwrap.sh when launching the "example" instance.

# Brave's SUID sandbox cannot work inside bwrap, so bwrap is the sandbox.
BRAVE_INNER_SANDBOX=0
```
To set this for all five default instances at once, use this helper. It won't overwrite config files you already have:  
```
./setup-brave-confs.sh alpha beta gamma
```





### Built-in profiles vs. bwrap

|                                                | Built-in profiles                      | bwrap instances                               |
| ---------------------------------------------- | -------------------------------------- | --------------------------------------------- |
| Cookies, logins, history, extensions, settings | Separate                               | Separate                                      |
| Browser processes                              | One shared Brave process tree          | Fully separate                                |
| Filesystem access                              | Full access to your whole home folder  | Only its own private folder                   |
| Your username, machine-id, host D-Bus          | Visible                                | Hidden                                        |
| Per-instance proxy or network settings         | No (Brave flags apply to all profiles) | Yes                                           |
| A crash or hang                                | Can affect all profiles                | Affects one instance                          |
| Brave's own renderer sandbox                   | Enabled                                | Disabled (needed `--no-sandbox` inside bwrap) |
| Setup effort                                   | None                                   | Scripts                                       |
