# Retort for Discourse

在每篇可回应的帖子底部显示笑脸按钮。点击按钮选择表情，点击已有的表情可以加入或撤销回应。数字表示选择该表情的人数，高亮表示自己已选择。其他打开同一话题的用户会收到更新。

本项目基于 [gdpelican/retort](https://github.com/gdpelican/retort) 的 `edba09c`，保留原有 MIT 许可、插件名 `retort`、站点设置和 `PostDetail` 数据格式。界面使用 Discourse 的 [Glimmer 帖子菜单](https://meta.discourse.org/t/341014) 和内置表情选择器。兼容性测试覆盖的分支及每次运行结果见 [GitHub Actions](https://github.com/xmmdzr/retort-new/actions/workflows/discourse-plugin.yml)。

## 在自托管站点安装或升级

先备份数据库和 `containers/app.yml`，建议先在测试站验证。若已安装原版 Retort，**替换原有的安装命令**，确保只有一个 `retort` 插件目录。旧的回应记录无需迁移。Retort 的数据和内置 Discourse Reactions 独立，两者同时启用时可能出现两套按钮。

以下适用于[标准单容器安装](https://meta.discourse.org/t/19157)。在 `/var/discourse/containers/app.yml` 现有的 `hooks.after_code` 中找到 `cd: $home/plugins` 对应的 `cmd`，保留其他插件命令。以下两种安装方式任选一种。

### 使用离线包

1. 将 `retort.tar.gz` 放到宿主机的 `/var/discourse/shared/standalone/`。标准单容器配置把该目录挂载为容器内的 `/shared`，自定义配置请核对路径。
2. 在上述 `cmd` 列表中添加一行。

   ```yaml
   - tar -xzf /shared/retort.tar.gz
   ```

3. 每次升级时替换离线包，再重建容器。保留压缩包供后续重建使用。

可在本仓库根目录自行生成包含 `retort/` 顶层目录的安装包。

```sh
git archive --format=tar.gz --prefix=retort/ -o retort.tar.gz HEAD plugin.rb app assets config lib LICENSE.md README.md
```

### 从 GitHub 克隆

当容器构建环境有仓库读取权限时，在上述 `cmd` 列表中添加下列命令。私有仓库需要预先配置只读凭据。请勿把令牌写入仓库 URL 或 `app.yml`。

```yaml
- git clone https://github.com/xmmdzr/retort-new.git retort
```

### 重建和验证

```sh
cd /var/discourse
./launcher rebuild app
```

重建会导致短暂停机。在管理后台搜索 `retort`，确认 `retort enabled` 和站点的 `enable emoji` 均已启用。使用有回帖权限的普通账号打开一个未归档的主题，分别在主帖和回复下点击笑脸，选择一个表情。刷新后确认计数仍在，再点同一个表情撤销。可在另一浏览器中登录第二个账号检查实时更新。

访客、被禁言的账号、无回帖权限的用户，以及隐藏、已删除、归档或禁用分类中的帖子不会显示按钮。若需停用，在管理后台关闭 `retort enabled`，已保存的回应会保留。

## 主要设置

| 设置名 | 作用 |
| --- | --- |
| `retort_limited_emoji_set` | 默认关闭，使用站点的完整表情选择器。开启后仅展示允许的表情。 |
| `retort_allowed_emojis` | 限定模式的可选表情，例如 `heart` 和 `+1`。 |
| `retort_allow_multiple_reactions` | 默认开启。关闭后在同一帖子选择新表情会替换自己之前的选择。 |
| `retort_disabled_categories` | 按分类名称禁用，多个名称以 `|` 分隔，不区分大小写。 |
| `retort_max_per_day` | 默认每天可添加 50 次，撤销不占用次数。信任级别 2–4 可分别设置倍数。 |

旧版数据按用户名记录，账号改名后历史回应仍会显示原用户名。原版截图保存在 `screenshots/`，实际布局取决于当前 Discourse 主题。

## 开发验证

把本仓库放在 Discourse 的 `plugins/retort` 目录。在已配置测试环境的 Discourse 根目录运行以下命令。

```sh
bin/rspec plugins/retort/spec
bin/rake 'plugin:qunit[retort]'
```

在插件目录可运行 `pnpm install --frozen-lockfile`、`pnpm lint:js` 和 `pnpm lint:prettier`。前端测试覆盖完整和限定选择器、计数更新、撤销与匿名访问，后端测试覆盖旧数据、权限、单选和多选模式及输入校验。
