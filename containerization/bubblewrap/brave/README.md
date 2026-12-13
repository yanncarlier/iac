# Run a Brave browser instance inside a Bubblewrap (bwrap) sandbox.

**Step 1:** Make the scripts executable and test one instance:  
```
sudo apt install bubblewrap
chmod +x ./*.sh
```
Installing

```
cp ./brave-bwrap.sh ./brave-launch-all.sh ./brave-setup-confs.sh ~/.local/bin/
```

Create a config file for the instance:  

```
./brave-setup-confs.sh example
```

This will create a config file: ~/brave-instances/example.conf

Launch

```
./brave-bwrap.sh example
```

Launch five (or more) at once  

```
./brave-launch-all.sh alpha beta gamma
```

### Logs and terminal noise

By default `brave-bwrap.sh` sends browser output to `/dev/null`, the same as
`brave-launch-all.sh`, so the terminal stays clean. Lines like
`ERROR:dbus/bus.cc ... Failed to connect to the bus` are expected and
harmless: the sandbox deliberately does not pass the host D-Bus into the
instance, so Brave logs an error each time it probes it (battery status via
UPower, media keys, desktop integration, ...) and then continues normally.

If an instance misbehaves, send its output to a file instead and watch it:

```
BRAVE_LOG=example.log ./brave-bwrap.sh example   # -> ~/brave-instances/example.log
tail -f ~/brave-instances/example.log
```

Absolute paths work too (`BRAVE_LOG=/tmp/example.log`). To see the output
directly in the terminal again: `BRAVE_LOG=terminal ./brave-bwrap.sh example`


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
