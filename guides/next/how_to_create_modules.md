# Creating Modules

Modules add custom sections to the Alchemy admin interface. Use them to manage your own models (events, products, orders) with Alchemy's built-in CRUD interface, authentication, and authorization.

You only need three things: a controller, a menu entry, and routes.

## Generator

Alchemy provides a generator that creates all the necessary files:

~~~ bash
bin/rails generate alchemy:module event
~~~

This generates:

| File | Purpose |
|------|---------|
| `app/controllers/admin/events_controller.rb` | Admin controller inheriting from `ResourcesController` |
| `app/models/events_ability.rb` | CanCanCan ability for authorization |
| `config/initializers/alchemy_event.rb` | Menu entry and ability registration |

It also adds the admin routes to `config/routes.rb`.

The rest of this guide explains what each piece does so you can customize or create modules manually.

## The Controller

Your module controller inherits from `Alchemy::Admin::ResourcesController`, which provides a full CRUD interface out of the box:

~~~ ruby
# app/controllers/admin/events_controller.rb
class Admin::EventsController < Alchemy::Admin::ResourcesController
end
~~~

That's it. The `ResourcesController` automatically generates index, new, create, edit, update, and destroy actions based on your model's attributes. It also handles search, pagination, sorting, and CSV export.

You can override any action or add your own logic as needed.

## Routes

Add admin routes for your resource. Make sure to define them **before** the Alchemy engine mount:

~~~ ruby
# config/routes.rb
Rails.application.routes.draw do
  namespace :admin do
    resources :events
  end

  mount Alchemy::Engine => "/"
end
~~~

::: warning
Alchemy uses a catch-all route for pages. Always mount your routes before `Alchemy::Engine`, otherwise they won't be reachable.
:::

## Menu Entry

<Badge type="tip" text="8.4+" /> Add your module to the admin navigation with `config.menu.add`:

~~~ ruby
# config/initializers/alchemy_event.rb
Alchemy.configure do |config|
  config.menu.add(
    name: "events",
    title: "Events",
    icon: "calendar",
    url: -> { main_app.admin_events_path },
    condition: -> { can?(:index, :admin_events) }
  )
end
~~~

`url` and `condition` are evaluated in the view context, so they can use route helpers like `main_app` or your engine's routing proxy, and the `can?` permission check.

Entries are listed in the order of the menu, so `config.menu.add` appends yours at the end. Use `config.menu.insert` to place it elsewhere, e.g. between Languages and Sites:

~~~ ruby
config.menu.insert(4, name: "events", title: "Events", url: -> { main_app.admin_events_path })
~~~

::: warning
Before Alchemy 9.0, menu entries were sorted by a `position` option. It is deprecated since Alchemy 8.4.2 and has been removed in Alchemy 9.0. See [Migrating from `position`](#migrating-from-position).
:::

::: warning
Add menu entries once, at boot. Unlike the old `register_module`, `config.menu.add` does not skip entries that are already present, so calling it inside a `to_prepare` block would add the entry again on every code reload in development.
:::

### Menu Entry Options

| Option | Type | Description |
|--------|------|-------------|
| `name` | `String` | Unique identifier of the entry |
| `title` | `String` | Display name or I18n key (e.g. `"modules.events"`) |
| `url` | `Proc` | Returns the link target. Evaluated in the view context |
| `condition` | `Proc` | Returns whether the entry is shown. Evaluated in the view context. Entries without a condition are shown to every admin user |
| `icon` | `String` | A [Remix icon](https://remixicon.com) name (e.g. `"calendar"`, `"shopping-bag"`) |
| `icon_style` | `String` | Remix icon style: `"line"` (default), `"fill"`, or `"none"` |
| `inline_image` | `String` | Raw HTML or inline SVG for a custom icon (used instead of `icon`) |
| `image` | `String` | Path to an image asset for the icon (used instead of `icon`) |
| `turbo` | `Boolean` | Set to `false` to load the entry's page without Turbo (Default: `true`) |
| `match_path` | `Regexp` | Marks the entry as active when the request path matches it |
| `children` | `Array` | Sub-navigation entries (see [Sub-Navigation](#sub-navigation)) |

::: info NOTE
The icon options are checked in order: `image`, `inline_image`, `icon`. If none is set, a default table icon is rendered.
:::

An entry is highlighted as active when the current page is its url or any page below it, so `/admin/events/1/edit` highlights an entry linking to `/admin/events`. Use `match_path` if your module's pages live elsewhere:

~~~ ruby
config.menu.add(
  name: "events",
  title: "Events",
  url: -> { main_app.admin_events_path },
  match_path: %r{\A/admin/(events|bookings)}
)
~~~

### Sub-Navigation

Add tabs within your module using `children`. Each child takes the same options as a menu entry:

~~~ ruby
config.menu.add(
  name: "events",
  title: "Events",
  icon: "calendar",
  url: -> { main_app.admin_events_path },
  condition: -> { can?(:index, :admin_events) },
  children: [
    {
      title: "Events",
      url: -> { main_app.admin_events_path },
      condition: -> { can?(:index, :admin_events) }
    },
    {
      title: "Locations",
      url: -> { main_app.admin_locations_path },
      condition: -> { can?(:index, :admin_locations) }
    }
  ]
)
~~~

The main entry is also active while one of its children is.

::: info NOTE
Each sub-navigation entry needs its own controller and routes.
:::

### Translating Titles

Titles are translated through I18n under the `alchemy` namespace. Use a key like `modules.events` to make it translatable:

~~~ ruby
config.menu.add(
  name: "events",
  title: "modules.events",
  ...
)
~~~

~~~ yaml
# config/locales/en.yml
en:
  alchemy:
    modules:
      events: Events
~~~

~~~ yaml
# config/locales/de.yml
de:
  alchemy:
    modules:
      events: Veranstaltungen
~~~

::: tip
See the [I18n guide](i18n) for all available translation scopes.
:::

## Authorization

Alchemy uses [CanCanCan](https://github.com/CanCanCommunity/cancancan) for authorization. Create an ability class and register it so Alchemy knows about your module's permissions:

~~~ ruby
# app/models/events_ability.rb
class EventsAbility
  include CanCan::Ability

  def initialize(user)
    if user.present? && user.alchemy_admin?
      can :manage, Event
      can :manage, :admin_events
    end
  end
end
~~~

The symbol `:admin_events` is derived from the controller path -- `/admin/events` becomes `:admin_events`. Use it in the menu entry's `condition`, so the entry is only shown to users who may use the module.

Register the ability in the same initializer as the menu entry:

~~~ ruby
# config/initializers/alchemy_event.rb
Alchemy.configure do |config|
  config.abilities.add("EventsAbility")

  config.menu.add(...)
end
~~~

:::warning
`Alchemy.register_ability` is deprecated since Alchemy 8.1 and has been removed in Alchemy 9.0.
:::

::: tip
You can define more granular permissions by checking for specific roles with `has_alchemy_role?` instead of `alchemy_admin?`. See the [CanCanCan documentation](https://github.com/CanCanCommunity/cancancan/wiki/Defining-Abilities) for details.
:::

## Resource Form

The `ResourcesController` renders default views for all CRUD actions. You can override any view by placing a file with the same name in your app:

~~~
app/views/admin/events/
  _form.html.erb     # The form for new/edit
  _table.html.erb    # The table on the index page
  index.html.erb     # The full index page
  new.html.erb       # Rendered in the Alchemy dialog
  edit.html.erb      # Rendered in the Alchemy dialog
~~~

The default form auto-generates fields from your model's database columns. It shows `name` and `title` first, followed by texts, selects, numbers, dates, booleans and tags. The start and end of a date range, like `starts_at` and `ends_at`, share a row. To change the order or to show fields under headings, [group the form fields](#grouping-form-fields) in your model.

To customize the form any further, create a `_form.html.erb` partial:

::: tip
`alchemy_form_for` is a wrapper around [Simple Form](https://github.com/heartcombo/simple_form). You can use all Simple Form input types and options.
:::

~~~ erb
<%= alchemy_form_for resource_instance_variable,
      url: resource_path(resource_instance_variable, search_filter_params) do |f| %>
  <%= f.input :name %>
  <%= f.input :starts_at, as: :date %>
  <%= f.input :description %>
  <%= f.submit Alchemy.t(:save) %>
<% end %>
~~~

## Resource Table

Alchemy renders index tables using the `Alchemy::Admin::Resource::Table` ViewComponent. Without any customization, it auto-generates columns from your model's database columns (skipping `id`, `created_at`, and `creator_id` by default) and adds edit and delete buttons. Columns are sorted with `name` first, `updated_at` last, and booleans near the end.

You can customize which attributes are skipped, restricted, or searchable by defining class methods on your model (see [Customizing attributes](#customizing-attributes)).

To customize the table rendering, create a `_table.html.erb` partial and use the component's block API:

~~~ erb
<%= render Alchemy::Admin::Resource::Table.new(
  resources_instance_variable,
  query: @query,
  search_filter_params: search_filter_params
) do |table| %>
  <% table.icon_column "calendar" %>
  <% table.column :name, sortable: true %>
  <% table.column :starts_at, sortable: true %>
  <% table.column :location do |event| %>
    <%= event.location&.name %>
  <% end %>
  <% table.edit_button %>
  <% table.delete_button %>
<% end %>
~~~

### Table Component Methods

`column(name, sortable: false, header: nil, type: nil, &block)`

Adds a table column. Without a block, the column renders the attribute value automatically. With a block, you control the cell content:

~~~ erb
<% table.column :name, sortable: true %>
<% table.column :status do |event| %>
  <span class="badge"><%= event.status %></span>
<% end %>
~~~

`icon_column(icon, style: nil, &block)`

Adds an icon column. Pass a fixed icon name or use a block to determine the icon per row:

~~~ erb
<% table.icon_column "calendar" %>
<% table.icon_column do |event| %>
  <%= event.active? ? "check" : "close" %>
<% end %>
~~~

`edit_button(tooltip: "Edit", dialog_title: nil, dialog_size: nil)`

Adds an edit button that opens the edit view in the Alchemy dialog.

`delete_button(tooltip: "Delete", confirm_message: "Are you sure?")`

Adds a delete button with a confirmation prompt.

::: tip
Alchemy uses its own admin views for pages, pictures, and attachments. You can browse them on [GitHub](https://github.com/AlchemyCMS/alchemy_cms/tree/main/app/views/alchemy/admin/resources) as a reference.
:::

## Resource Cards <Badge type="tip" text="9.0+" />

Resources that are recognized by an image, like products, real estate, books or locations, can be shown as a grid of cards instead of a table. Each card shows an image, a title, a list of attributes and buttons.

To show cards, override the `_resource_table.html.erb` partial and render the `Alchemy::Admin::Resource::Cards` component:

~~~ erb
<%= render Alchemy::Admin::Resource::Cards.new(
  resources_instance_variable,
  query: @query,
  search_filter_params: search_filter_params,
  icon: "shopping-cart"
) do |cards| %>
  <% cards.image { |product| product.picture } %>
  <% cards.title :name, sortable: true %>
  <% cards.attribute :price, sortable: true %>
  <% cards.attribute :category do |product| %>
    <%= product.category&.name %>
  <% end %>
  <% cards.edit_button %>
  <% cards.delete_button %>
<% end %>
~~~

Without a block, the cards use the first attribute of your model (usually `name`) as the title and show the other attributes below it, like the auto-generated table.

### Cards Component Methods

`image(&block)`

Adds an image to each card. The block can return an `Alchemy::Picture`, an image URL (for example from Active Storage), or `nil`. Without an image, the card shows the `icon` passed to the component, or an image icon.

`title(name = nil, sortable: false, &block)`

Sets the title of each card. Pass an attribute name, or use a block to render the title yourself.

`attribute(name, label: nil, sortable: false, type: nil, &block)`

Adds a labeled attribute. Without a block, the value is rendered like in the table. The label defaults to the translated attribute name.

`edit_button`, `delete_button` and `with_action`

Add buttons to each card. They take the same options as in the table.

::: tip
Cards have no column headers to sort by. Instead, the cards show a sorting select with all attributes you mark as `sortable: true`.
:::

## Customizing Attributes

By default, Alchemy skips `id`, `created_at`, and `creator_id` from the table and form views, and shows `updated_at` in the table only. You can customize this behavior by defining class methods on your model.

### Skipping Attributes

Hide attributes from both the table and the form:

~~~ ruby
class Event < ApplicationRecord
  def self.skipped_alchemy_resource_attributes
    %w[id created_at updated_at secret_token]
  end
end
~~~

### Restricting Attributes

Restricted attributes are shown in the table but cannot be edited in the form:

~~~ ruby
class Event < ApplicationRecord
  def self.restricted_alchemy_resource_attributes
    %w[synced_at external_id]
  end
end
~~~

### Grouping Form Fields <Badge type="tip" text="9.0+" />

Show related fields together under a heading:

~~~ ruby
class Event < ApplicationRecord
  def self.alchemy_resource_form_groups
    {
      details: %w[name description event_type location_id],
      schedule: %w[starts_at ends_at lunch_starts_at lunch_ends_at]
    }
  end
end
~~~

Groups and their fields are shown in the given order. Use the column names, so `location_id` instead of `location` for a relation. All other fields, including the tags, are shown in the default order in a last group called "Other". To show the tags in one of your groups, list `tag_list`. To move the "Other" group, define a group named `other`. Skipped and restricted attributes stay hidden, even if a group lists them.

The timestamps `created_at` and `updated_at` are only editable if a group lists them. As `created_at` is skipped by default, you also need to [skip a different set of attributes](#skipping-attributes) to edit it.

Forms of models that do not define any groups have no headings.

The heading is the humanized name of the group. Translate it in your locale file:

~~~ yaml
# config/locales/alchemy.en.yml
en:
  alchemy:
    resource_form_groups:
      event:
        schedule: "Date and time"
~~~

### Searchable Attributes

By default, all `string` and `text` columns are searchable. To override:

~~~ ruby
class Event < ApplicationRecord
  def self.searchable_alchemy_resource_attributes
    %w[name description location_name]
  end
end
~~~

### Belongs-to Relations

Alchemy can display associated record names instead of foreign key IDs. Define `alchemy_resource_relations` to configure this:

~~~ ruby
class Event < ApplicationRecord
  belongs_to :location

  def self.alchemy_resource_relations
    {
      location: { attr_method: "name", attr_type: "string" }
    }
  end
end
~~~

This replaces the `location_id` column in the table and form with a select box showing each location's `name`.

## Modules in Engines

If you are packaging your module as a Rails engine, link the menu entry through your engine's routing proxy and add it from an engine initializer:

~~~ ruby
# lib/my_shop/engine.rb
module MyShop
  class Engine < ::Rails::Engine
    isolate_namespace MyShop
    engine_name "my_shop"

    initializer "my_shop.admin_menu" do
      Alchemy.configure do |config|
        config.menu.add(
          name: "shop",
          title: "Shop",
          icon: "shopping-bag",
          url: -> { my_shop.admin_products_path },
          condition: -> { can?(:index, :my_shop_admin_products) }
        )
      end
    end
  end
end
~~~

::: info NOTE
The routing proxy (`my_shop` above) is named after the `engine_name` set in your `Rails::Engine` class. Resource controllers in your engine use the engine's routes automatically.
:::

Mount your engine **before** Alchemy in the host app's routes:

~~~ ruby
# config/routes.rb
Rails.application.routes.draw do
  mount MyShop::Engine => "/"
  mount Alchemy::Engine => "/"
end
~~~

::: tip
The [alchemy-devise](extensions#alchemy-devise) and [alchemy-solidus](extensions#alchemy-solidus) extensions are good examples of engine-based modules. See [Extensions](extensions) for more.
:::

## Migrating from `register_module`

Before Alchemy 8.4, modules were added to the navigation with `Alchemy::Modules.register_module`. It is deprecated since Alchemy 8.4 and has been removed in Alchemy 9.0.

The 8.4 upgrade task rewrites `register_module` calls that use a plain hash into `config.menu.add` and lists everything it could not rewrite. Run it on Alchemy 8.4, before you upgrade to 9.0:

~~~ bash
bin/rails alchemy:upgrade
~~~

To migrate a call by hand, move the keys of the `navigation` hash to the entry itself and replace `controller` and `action` with `url` and `condition`:

| `register_module` | `config.menu.add` |
|-------------------|-------------------|
| `navigation: {name: ...}` | `title: ...` |
| `navigation: {controller: ..., action: ...}` | `url: -> { ... }` and `condition: -> { can?(...) }` |
| `navigation: {sub_navigation: [...]}` | `children: [...]` |
| `navigation: {"icon-style": ...}` | `icon_style: ...` |
| `navigation: {data: {turbo: false}}` | `turbo: false` |
| `navigation: {params: {...}}` | No longer supported, add the parameters to the `url` instead |
| `position: ...` | `config.menu.insert(index, ...)`, see [Migrating from `position`](#migrating-from-position) |

The partials `alchemy/admin/_main_navi`, `alchemy/admin/partials/_main_navigation_entry` and `alchemy/admin/partials/_sub_navigation` have been replaced by the `Alchemy::Admin::MainNavigation` components. If your app overrides one of them, move your changes into a menu entry or into the `:alchemy_main_navigation` content block, which is still rendered at the end of the navigation.

## Migrating from `position` <Badge type="tip" text="9.0+" />

Up to Alchemy 8.4, menu entries were sorted by their `position`. Alchemy's own entries used the positions `1` to `7`, and entries without a position were listed last. Since Alchemy 9.0 the entries are listed in the order of `config.menu` instead.

Remove the `position` and insert the entry at the index it was sorted to. A position of `4.5`, for example, placed the entry between Languages (`4`) and Sites (`5`), so it now goes to index `4`:

~~~ ruby
# Before
config.menu.add(name: "events", title: "Events", position: 4.5)

# After
config.menu.insert(4, name: "events", title: "Events")
~~~

Entries positioned after Alchemy's own entries are appended with `config.menu.add` in the order you want them to appear.

The upgrade task rewrites `config.menu.add` calls with a plain number as position and lists everything it could not rewrite:

~~~ bash
bin/rails alchemy:upgrade
~~~
