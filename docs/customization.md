[Back to README](../README.md)

# Customization

You can change any dotfile without editing the repo's default files. Put your version in a `dots-custom` folder. Files there replace the matching files in `dots` when you load the configs.

This keeps your tweaks apart from the main configuration, so updates are easier.

> [!NOTE]
> A file in `dots-custom` wins only when its path matches the path in `dots`.

## Example: a custom Kitty config

1. Create your config file at `dots-custom/config/kitty/kitty.conf`.
   - You can copy the original from `dots/config/kitty/kitty.conf` as a starting point.
2. Edit your new file.

## Apply your changes

Run the main script and select **Load Dotfile Configurations**:

```bash
bash main.sh
```

| Folder | Role |
|--------|------|
| `dots` | Default configs from the repo |
| `dots-custom` | Your overrides, same paths as `dots` |
