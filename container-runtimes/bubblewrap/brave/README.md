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
  





