# Redverk Tags

Fast, colored tags for Redmine issues. Type to add, click to filter.

![Adding a tag on an issue page](docs/issue.png)

- **On the issue page:** click *Edit tags*, type a few letters, press Enter. No edit form needed.
- **In issue lists:** a *Tags* column, and filters for issues with *any* or *all* of the tags. Works in saved queries, CSV and PDF.
- **Many issues at once:** from the right-click menu, or add and remove tags in bulk edit.
- **Tidy:** rename or merge tags, and issues and saved queries follow. Unused tags disappear by themselves.
- **Private:** nobody is told about tags on issues they can't see.
- **Also:** history, copying, REST API, and import from other tag plugins. In English, Swedish and German.

Works with Redmine 5.1, 6.0, 6.1 and 7.0 on SQLite, PostgreSQL and MySQL. No extra gems.

## Install

1. Put the plugin in Redmine's `plugins` folder. The folder must be named `redverk_tags`.
2. Create its tables, from Redmine's own folder:

   ```sh
   bundle exec rake redmine:plugins:migrate RAILS_ENV=production
   ```
3. Restart Redmine.

To upgrade, replace the folder and repeat steps 2 and 3.

**Uninstall.** This deletes all tags:

```sh
bundle exec rake redmine:plugins:migrate NAME=redverk_tags VERSION=0 RAILS_ENV=production
rm -r plugins/redverk_tags
```

## Use

| To | Do this |
|---|---|
| Add a tag | Type and press Enter. An existing tag that starts with your text is chosen first. |
| Create a tag exactly as typed | End it with a comma, or choose *Create* in the list |
| Remove the last tag | Backspace in the empty field |
| Save on the issue page | Enter in the empty field, or *Save* |
| Show tags in issue lists | Add the *Tags* column under *Options*, or for everyone under *Administration › Settings › Issue tracking* |

Good to know:

- Anyone who may edit an issue may change its tags.
- Tags are shared by all projects, so an issue keeps its tags when it moves.
- Upper and lower case don't matter: *API* and *api* are the same tag. The first spelling is kept.
- Tag changes made on the issue page are in the history, but don't send email. Changes made in the edit form, bulk edit or the right-click menu follow Redmine's email settings.

## Administration

*Administration › Tags* lists all tags. Rename one, change its color, delete it, or select several and merge them.
*Always suggest* offers a tag to everyone, and keeps it even if no issue uses it.

Under *Administration › Plugins › Redverk Tags › Configure* you can let only administrators create tags, and hide the tags in the sidebar.

## REST API

```
GET /issues/12.json?include=tags          "tags": ["billing", "pdf"]
GET /issues.json?include=tags
```

Send `tag_names` to replace the tags when you create or update an issue, or change some of them with
`add_tag_names` and `remove_tag_names`:

```sh
curl -X PUT -H "X-Redmine-API-Key: $KEY" -H "Content-Type: application/json" \
  -d '{"issue": {"add_tag_names": ["billing"]}}' https://redmine.example.com/issues/12.json
```

## Import from another tag plugin

If the other plugin has a table with tag names, and one that links them to issues with the columns `tag_id`,
`taggable_id` and `taggable_type`, this copies them. The old tables aren't changed.

```sh
bundle exec rake redverk_tags:import TAGS=tags TAGGINGS=taggings RAILS_ENV=production
```

Colors aren't copied. Back up your database first.

## Develop

```sh
test/docker/test.sh 7.0                                  # all tests on Redmine 7.0
test/docker/test.sh 6.1 test/unit/redverk_tag_test.rb    # one file
```

You need Docker or Podman. The first run builds an image. All text is in `config/locales`; translations are welcome.

## License

GPL, version 2 or later. See [LICENSE](LICENSE).
