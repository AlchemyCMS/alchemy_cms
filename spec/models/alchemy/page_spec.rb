# frozen_string_literal: true

require "rails_helper"

module Alchemy
  describe Page do
    it { is_expected.to have_many(:folded_pages).dependent(:destroy) }
    it { is_expected.to have_many(:legacy_urls).dependent(:destroy) }
    it { is_expected.to have_many(:versions) }
    it { is_expected.to have_many(:elements) }
    it { is_expected.to have_many(:all_elements) }
    it { is_expected.to have_many(:ingredients) }
    it { is_expected.to have_many(:all_ingredients) }
    it { is_expected.to have_one(:draft_version) }
    it { is_expected.to have_one(:public_version) }

    it_behaves_like "a relatable resource",
      resource_factory_name: "alchemy_page",
      ingredient_factory_name: "alchemy_ingredient_page"

    let(:language) { create(:alchemy_language, :german, default: true) }
    let(:klingon) { create(:alchemy_language, :klingon) }
    let(:language_root) { create(:alchemy_page, :language_root) }
    let(:page) { mock_model(Page, page_layout: "foo") }
    let(:public_page) { create(:alchemy_page, :public) }
    let(:news_page) { create(:alchemy_page, :public, page_layout: "news", autogenerate_elements: true) }

    it { is_expected.to have_one(:site) }

    # Validations

    context "validations" do
      context "Creating a normal content page" do
        let(:contentpage) { build(:alchemy_page) }
        let(:with_same_urlname) { create(:alchemy_page, urlname: "existing_twice") }
        let(:global_with_same_urlname) { create(:alchemy_page, :layoutpage, urlname: "existing_twice") }

        context "when its urlname exists as global page" do
          before { global_with_same_urlname }

          it "it should be possible to save." do
            contentpage.urlname = "existing_twice"
            expect(contentpage).to be_valid
          end
        end

        context "with page having same urlname" do
          before { with_same_urlname }

          it "should not be valid" do
            contentpage.urlname = "existing_twice"
            expect(contentpage).not_to be_valid
          end

          context "with another parent" do
            let(:other_parent) { create(:alchemy_page) }

            it "should be valid" do
              contentpage.urlname = "existing_twice"
              contentpage.parent = other_parent
              expect(contentpage).to be_valid
            end
          end
        end
      end

      context "a page not being a language_root and without parent" do
        let(:page) { build(:alchemy_page, parent: nil, layoutpage: false) }

        it { expect(page).to_not be_valid }
      end

      context "a page being a language_root and without parent" do
        let(:page) { build(:alchemy_page, parent: nil, layoutpage: true) }

        it { expect(page).to be_valid }
      end

      context "a page without page_layout" do
        let(:page) { build(:alchemy_page, page_layout: nil) }

        it { expect(page).to_not be_valid }
      end
      context "a page must have a unique name within the same parent" do
        let!(:homepage) { create(:alchemy_page, :language_root) }
        let!(:existing_page) { create(:alchemy_page, parent: homepage, name: "Unique Name") }
        it {
          expect {
            create(:alchemy_page, name: existing_page.name, parent: homepage)
          }.to raise_error(ActiveRecord::RecordInvalid, /has already been taken/)
        }
        it {
          expect {
            create(:alchemy_page, name: existing_page.name.upcase, parent: homepage)
          }.to raise_error(ActiveRecord::RecordInvalid, /has already been taken/)
        }
      end
    end

    # Callbacks

    context "callbacks" do
      let(:page) do
        create(:alchemy_page, name: "My Testpage", language: language, parent: language_root)
      end

      context "after_initialize" do
        let(:page) do
          build(:alchemy_page, language: language, parent: language_root)
        end

        it "builds a version" do
          expect(page.draft_version).to be_present
        end

        context "if there is already a version" do
          let(:page) do
            build(:alchemy_page, language: language, parent: language_root)
          end

          it "builds no additional version" do
            expect { page.save! }.to_not change { page.versions.length }
          end
        end

        context "if draft_version is set via nested attributes" do
          let(:page) do
            build(:alchemy_page, language: language, parent: language_root,
              draft_version_attributes: {meta_description: "Test"})
          end

          it "has exactly one version" do
            page.save!
            expect(page.versions.length).to eq(1)
          end

          it "sets it on the draft version" do
            page.save!
            expect(page.draft_version.meta_description).to eq("Test")
          end
        end

        context "for persisted pages" do
          let!(:persisted_page) do
            create(:alchemy_page, language: language, parent: language_root)
          end

          let(:page) do
            Alchemy::Page.find(persisted_page.id)
          end

          it "does not load draft_version association" do
            expect(page.association(:draft_version)).not_to be_loaded
          end

          it "still provides draft_version when accessed" do
            expect(page.draft_version).to be_present
          end
        end
      end

      context "before_save" do
        it "should not set the title automatically if the name changed but title is not blank" do
          page.name = "My Renaming Test"
          page.save
          page.reload
          expect(page.title).to eq("My Testpage")
        end

        it "should not automatically set the title if it changed its value" do
          page.draft_version.title = "I like SEO"
          page.save
          page.reload
          expect(page.title).to eq("I like SEO")
        end
      end

      context "after_update" do
        context "urlname has changed" do
          it "should store legacy url" do
            page.urlname = "new-urlname"
            page.save!
            expect(page.legacy_urls).not_to be_empty
            expect(page.legacy_urls.first.urlname).to eq("my-testpage")
          end

          it "should not store legacy url twice for same urlname" do
            page.urlname = "new-urlname"
            page.save!
            page.urlname = "my-testpage"
            page.save!
            page.urlname = "another-urlname"
            page.save!
            expect(page.legacy_urls.count { |u| u.urlname == "my-testpage" }).to eq(1)
          end
        end

        context "urlname has not changed" do
          it "should not store a legacy url" do
            page.urlname = "my-testpage"
            page.save!
            expect(page.legacy_urls).to be_empty
          end
        end
      end

      context "after_move" do
        let(:parent_1) { create(:alchemy_page, name: "Parent 1") }
        let(:parent_2) { create(:alchemy_page, name: "Parent 2") }
        let(:page) { create(:alchemy_page, parent: parent_1, name: "Page") }

        it "updates the urlname" do
          expect(page.urlname).to eq("parent-1/page")
          page.move_to_child_of parent_2
          expect(page.urlname).to eq("parent-2/page")
        end
      end

      context "Saving a normal page" do
        let(:page) do
          build(:alchemy_page, language_code: nil, language: klingon, autogenerate_elements: true)
        end

        it "sets the language code" do
          page.save!
          expect(page.language_code).to eq("kl")
        end

        it "autogenerates the elements on the draft version" do
          page.save!
          expect(page.draft_version.elements).not_to be_empty
        end

        context "with children getting restricted set to true" do
          before do
            page.save
            @child1 = create(:alchemy_page, name: "Child 1", parent: page)
            page.reload
            page.restricted = true
            page.save
          end

          it "restricts all its children" do
            @child1.reload
            expect(@child1.restricted?).to be_truthy
          end
        end

        context "with children getting restricted roles changed" do
          before do
            page.save
            @child1 = create(:alchemy_page, name: "Child 1", parent: page)
            @grandchild = create(:alchemy_page, name: "Grandchild", parent: @child1)
            page.reload
            page.update!(restricted: true, permitted_roles: %w[restricted_test])
          end

          it "passes its restricted roles to all its children" do
            expect(@child1.reload.permitted_roles).to eq(%w[restricted_test])
            expect(@grandchild.reload.permitted_roles).to eq(%w[restricted_test])
          end

          context "and the roles change again while already restricted" do
            before do
              page.reload.update!(permitted_roles: %w[member])
            end

            it "passes the new roles down" do
              expect(@child1.reload.permitted_roles).to eq(%w[member])
              expect(@grandchild.reload.permitted_roles).to eq(%w[member])
            end
          end

          context "and the page gets unrestricted again" do
            before do
              page.reload.update!(restricted: false)
            end

            it "unrestricts its children" do
              expect(@child1.reload.restricted?).to be(false)
              expect(@grandchild.reload.restricted?).to be(false)
            end
          end
        end

        context "with restricted parent" do
          let(:new_page) { create(:alchemy_page, name: "New Page", parent: page) }

          before do
            page.save
            page.update!(restricted: true, permitted_roles: %w[member restricted_test])
          end

          it "child is also restricted" do
            expect(new_page.restricted?).to be_truthy
          end

          it "child inherits the restricted roles" do
            expect(new_page.permitted_roles).to eq(%w[member restricted_test])
          end

          it "child can remove an inherited role" do
            new_page.update!(permitted_roles: %w[member])
            expect(new_page.reload.permitted_roles).to eq(%w[member])
          end

          it "child can not remove all of its roles" do
            expect(new_page.update(permitted_roles: [])).to be(false)
            expect(new_page.reload.permitted_roles).to eq(%w[member restricted_test])
          end

          it "child keeps its own roles on subsequent saves" do
            new_page.update!(permitted_roles: %w[member])
            new_page.reload.update!(name: "Renamed")
            expect(new_page.reload.permitted_roles).to eq(%w[member])
          end

          it "child is overruled again when the parent changes its roles" do
            new_page.update!(permitted_roles: %w[member])
            page.reload.update!(permitted_roles: %w[restricted_test])
            expect(new_page.reload.permitted_roles).to eq(%w[restricted_test])
          end
        end

        context "with autogenerate_elements set to false" do
          before do
            page.autogenerate_elements = false
          end

          it "should not autogenerate the elements" do
            page.save
            expect(page.elements).to be_empty
          end
        end
      end

      context "destruction" do
        let!(:page) { create(:alchemy_page, autogenerate_elements: true) }

        it "destroys elements along with itself" do
          expect { page.destroy! }.to change(Alchemy::Element, :count).from(3).to(0)
        end

        context "with a page ingredient pointing to the page" do
          let!(:ingredient) { create(:alchemy_ingredient_page, page: page) }

          it "nullifies the foreign key on the ingredient" do
            expect { page.destroy! }.to change { ingredient.reload.related_object_id }.from(page.id).to(nil)
          end
        end

        context "with a descendant page attached to a menu node" do
          let!(:page) { create(:alchemy_page) }
          let!(:child_page) { create(:alchemy_page, parent: page) }
          let!(:node) { create(:alchemy_node, page: child_page, parent: create(:alchemy_node)) }

          it "prevents destruction of the parent page" do
            expect(page.destroy).to be false
            expect(page.errors[:descendants]).to include(
              ::I18n.t(
                "activerecord.errors.models.alchemy/page.attributes.descendants.still_attached_to_nodes",
                page_names: child_page.name
              )
            )
          end
        end

        context "with a sibling page attached to a menu node" do
          # Regression: awesome_nested_set's before_destroy closes the nested-set
          # gap by shifting following siblings' lft/rgt leftward, so the next
          # sibling lands exactly on the destroyed leaf's lft. The inclusive
          # comparison the `descendants` helper uses then matches it as a
          # descendant unless we restrict to strict bounds.
          let!(:parent) { create(:alchemy_page) }
          let!(:page) { create(:alchemy_page, parent: parent) }
          let!(:sibling) { create(:alchemy_page, parent: parent) }
          let!(:node) { create(:alchemy_node, page: sibling, parent: create(:alchemy_node)) }

          it "allows destruction of the leaf page" do
            expect(page.destroy).to be_truthy
            expect(page.errors[:descendants]).to be_empty
          end

          it "does not destroy the sibling" do
            page.destroy
            expect(Alchemy::Page.exists?(sibling.id)).to be true
          end
        end
      end
    end

    # ClassMethods (a-z)

    describe ".layouts_repository=" do
      let(:dummy_repo) { Class.new }

      it "should be able to set another repository class" do
        expect(Alchemy::Page.layouts_repository = dummy_repo).to eq(dummy_repo)
      end

      after { Alchemy::Page.instance_variable_set(:@_layouts_repository, nil) }
    end

    describe ".url_path_class" do
      subject { described_class.url_path_class }

      it { is_expected.to eq(Alchemy::Page::UrlPath) }

      context "if set to another url path class" do
        let(:url_path_class) { Class.new(Alchemy::Page::UrlPath) }

        before do
          described_class.url_path_class = url_path_class
        end

        it { is_expected.to eq(url_path_class) }

        after { described_class.instance_variable_set(:@_url_path_class, nil) }
      end
    end

    describe ".url_path" do
      let(:page) { create(:alchemy_page, name: "Foo") }

      subject { page.url_path }

      it { is_expected.to eq("/foo") }

      context "with optional parameters" do
        subject { page.url_path({page: 2}) }

        it { is_expected.to eq("/foo?page=2") }
      end

      context "with a custom url_path_class" do
        let(:url_path_class) { Struct.new(:page, :params, :wildcard_params) { def call = "/bar" } }

        before do
          described_class.url_path_class = url_path_class
        end

        after do
          described_class.url_path_class = Alchemy::Page::UrlPath
        end

        it { is_expected.to eq("/bar") }
      end

      context "with wildcard params" do
        let(:page) { create(:alchemy_page, page_layout: "page_with_wildcard_url") }

        subject { page.url_path(wildcard_params: {slug: 42}) }

        it { is_expected.to eq("/42") }
      end
    end

    describe ".all_from_clipboard_for_select" do
      context "with clipboard holding pages having non unique page layout" do
        it "should return the pages" do
          page_1 = create(:alchemy_page, language: language)
          page_2 = create(:alchemy_page, language: language, name: "Another page")
          clipboard = [
            {"id" => page_1.id.to_s, "action" => "copy"},
            {"id" => page_2.id.to_s, "action" => "copy"}
          ]
          expect(Page.all_from_clipboard_for_select(clipboard, language.id)).to include(page_1, page_2)
        end
      end

      context "with clipboard holding a page having unique page layout" do
        it "should not return any pages" do
          page_1 = create(:alchemy_page, language: language, page_layout: "contact")
          clipboard = [
            {"id" => page_1.id.to_s, "action" => "copy"}
          ]
          expect(Page.all_from_clipboard_for_select(clipboard, language.id)).to eq([])
        end
      end

      context "with clipboard holding two pages. One having a unique page layout." do
        it "should return one page" do
          page_1 = create(:alchemy_page, language: language, page_layout: "standard")
          page_2 = create(:alchemy_page, name: "Another page", language: language, page_layout: "contact")
          clipboard = [
            {"id" => page_1.id.to_s, "action" => "copy"},
            {"id" => page_2.id.to_s, "action" => "copy"}
          ]
          expect(Page.all_from_clipboard_for_select(clipboard, language.id)).to eq([page_1])
        end
      end

      context "with clipboard holding layoutpages and pages." do
        let(:page_1) { create(:alchemy_page, :layoutpage, language: language) }
        let(:page_2) { create(:alchemy_page, language: language) }

        it "should only return layoutpages" do
          clipboard = [
            {"id" => page_1.id.to_s, "action" => "copy"},
            {"id" => page_2.id.to_s, "action" => "copy"}
          ]
          expect(Page.all_from_clipboard_for_select(clipboard, language.id, layoutpages: true)).to eq([page_1])
        end
      end
    end

    describe ".all_last_edited_from" do
      let(:user) { create(:alchemy_dummy_user) }
      let!(:edited_page_1) { create(:alchemy_page, updater: user).tap { _1.update_columns(updated_at: 1.day.ago) } }
      let!(:edited_page_2) { create(:alchemy_page, updater: user) }

      it "returns pages that were edited by the given user" do
        expect(Page.all_last_edited_from(user)).to eq([edited_page_2, edited_page_1])
      end
    end

    describe ".locked" do
      let!(:locked_page) { create(:alchemy_page, :locked) }

      subject { Page.locked }

      it "returns pages that are locked by a user" do
        is_expected.to include(locked_page)
      end
    end

    describe ".locked_by" do
      let(:user) { double(:user, id: 1, class: DummyUser) }

      before do
        create(:alchemy_page, :public, :locked, locked_by: 53) # This page must not be part of the collection
        allow(user.class).to receive(:primary_key)
          .and_return("id")
      end

      it "should return the correct page collection blocked by a certain user" do
        page = create(:alchemy_page, :public, :locked, locked_by: 1)
        expect(Page.locked_by(user).pluck(:id)).to eq([page.id])
      end

      context "with user class having a different primary key" do
        let(:user) { double(:user, user_id: 123, class: DummyUser) }

        before do
          allow(user.class).to receive(:primary_key)
            .and_return("user_id")
        end

        it "should return the correct page collection blocked by a certain user" do
          page = create(:alchemy_page, :public, :locked, locked_by: 123)
          expect(Page.locked_by(user).pluck(:id)).to eq([page.id])
        end
      end
    end

    describe ".contentpages" do
      let!(:layoutpage) do
        create :alchemy_page, :layoutpage, {
          name: "layoutpage",
          language: klingon
        }
      end

      let!(:klingon_lang_root) do
        create :alchemy_page, :language_root, {
          name: "klingon_lang_root",
          language: klingon
        }
      end

      let!(:contentpage) do
        create :alchemy_page, {
          name: "contentpage",
          parent: language_root
        }
      end

      subject { Page.contentpages }

      it "returns a collection of contentpages" do
        is_expected.to include(
          language_root,
          klingon_lang_root,
          contentpage
        )
      end

      it "does not contain layout pages" do
        is_expected.to_not include(layoutpage)
      end
    end

    describe ".copy" do
      let(:page) { create(:alchemy_page, name: "Source") }

      subject { Page.copy(page) }

      it "the copy should have added (copy) to name" do
        expect(subject.name).to eq("#{page.name} (Copy)")
      end
    end

    describe ".copy_elements" do
      let(:page) { create(:alchemy_page) }
      let(:page_2) { create(:alchemy_page) }
      let!(:element_1) { create(:alchemy_element, page_version: page.draft_version) }
      let!(:element_2) { create(:alchemy_element, page_version: page.draft_version) }
      let!(:element_3) { create(:alchemy_element, page_version: page.draft_version) }
      let!(:fixed_element_1) { create(:alchemy_element, :fixed, page_version: page.draft_version) }
      let!(:fixed_element_2) { create(:alchemy_element, :fixed, page_version: page.draft_version) }

      subject(:copy_elements) { Page.copy_elements(page, page_2) }

      it "should keep original order of fixed and non-fixed elements" do
        elements = copy_elements
        expect(elements.map(&:position)).to match([
          element_1.position,
          element_2.position,
          element_3.position,
          fixed_element_1.position,
          fixed_element_2.position
        ])
      end
    end

    describe ".create" do
      context "before/after filter" do
        it "should automatically set the title from its name" do
          page = create(:alchemy_page, name: "My Testpage", language: language, parent: language_root)
          expect(page.title).to eq("My Testpage")
        end

        it "should get a webfriendly urlname" do
          page = create(:alchemy_page, name: "klingon$&stößel ", language: language, parent: language_root)
          expect(page.urlname).to eq("klingon-stoessel")
        end

        context "with no name set" do
          it "should not set a urlname" do
            page = Page.create(name: "", language: language, parent: language_root)
            expect(page.urlname).to be_blank
          end
        end

        it "should generate a two letter urlname from two letter name" do
          page = create(:alchemy_page, name: "Au", language: language, parent: language_root)
          expect(page.urlname).to eq("au")
        end

        it "should generate a three letter urlname from two letter name with umlaut" do
          page = create(:alchemy_page, name: "Aü", language: language, parent: language_root)
          expect(page.urlname).to eq("aue")
        end

        it "should generate a one letter urlname from one letter name" do
          page = create(:alchemy_page, name: "A", language: language, parent: language_root)
          expect(page.urlname).to eq("a")
        end

        it "should add a user stamper" do
          page = create(:alchemy_page, name: "A", language: language, parent: language_root)
          expect(page.class.stamper_class.to_s).to eq("DummyUser")
        end

        context "with language already given" do
          let(:page) { create(:alchemy_page, parent: language_root, language: language_root.language) }

          it "does not set the language again" do
            expect(page).not_to receive(:set_language)
            page
          end
        end

        context "with no language given" do
          context "with parent given" do
            let!(:page) { create(:alchemy_page, parent: language_root, language: nil) }

            it "sets the language from parent" do
              expect(page.language).to eq(language_root.language)
            end
          end

          context "with no parent given" do
            let!(:current_language) { create(:alchemy_language, default: true) }
            let!(:page) { create(:alchemy_page, language: nil) }

            it "sets the current language" do
              expect(page.language).to eq(current_language)
            end
          end
        end
      end
    end

    describe ".language_roots" do
      let!(:language_root) { create(:alchemy_page, :language_root) }

      it "should return 1 language_root" do
        expect(Page.language_roots.to_a).to eq([language_root])
      end
    end

    describe ".layoutpages" do
      let!(:layoutpage) { create(:alchemy_page, :layoutpage) }

      it "should return layoutpages" do
        expect(Page.layoutpages.to_a).to eq([layoutpage])
      end
    end

    describe ".not_locked" do
      let!(:not_locked) { create(:alchemy_page, :language_root) }

      it "should return pages that are not blocked by a user at the moment" do
        expect(Page.not_locked.to_a).to eq([not_locked])
      end
    end

    describe ".not_restricted" do
      let!(:not_restricted) { create(:alchemy_page, :language_root) }

      it "should return accessible pages" do
        expect(Page.not_restricted.to_a).to eq([not_restricted])
      end
    end

    describe ".published" do
      subject(:published) { Page.published }

      let!(:public_one) { create(:alchemy_page, :public) }
      let!(:public_two) { create(:alchemy_page, :public, public_on: Date.tomorrow) }
      let!(:non_public_page) { create(:alchemy_page) }
      let!(:page_with_non_public_language) { create(:alchemy_page, :public, language: non_public_language) }
      let(:non_public_language) { create(:alchemy_language, :german, public: false) }

      it "returns pages with public page version" do
        expect(published).to include(public_one)
        expect(published).to_not include(public_two)
        expect(published).to_not include(non_public_page)
        expect(published).to_not include(page_with_non_public_language)
      end

      context "with a page scheduled for a future publication window" do
        let!(:scheduled_page) do
          create(:alchemy_page, :public, public_on: Date.tomorrow, public_until: Date.tomorrow + 2.days)
        end

        it "does not return the page" do
          expect(published).to_not include(scheduled_page)
        end
      end
    end

    describe ".not_public" do
      subject(:not_public) { Page.not_public }

      let!(:public_one) { create(:alchemy_page, :public) }
      let!(:not_yet_public) { create(:alchemy_page, :public, public_on: Date.tomorrow) }
      let!(:non_public_page) { create(:alchemy_page) }

      it "returns pages without any public page version" do
        expect(not_public).to_not include(public_one)
        expect(not_public).to include(not_yet_public)
        expect(not_public).to include(non_public_page)
      end
    end

    describe ".public_language_roots" do
      let!(:public_language_root) { create(:alchemy_page, :public, :language_root) }

      it "should return pages that public language roots" do
        expect(Page.public_language_roots.to_a).to eq([public_language_root])
      end
    end

    describe ".restricted" do
      let!(:restricted) { create(:alchemy_page, :restricted) }

      it "should return restricted pages" do
        expect(Page.restricted.to_a).to eq([restricted])
      end
    end

    describe ".readable_by" do
      def user_with(*roles)
        double("User", alchemy_roles: roles)
      end

      let!(:public_page) { create(:alchemy_page, name: "Public", restricted: false) }
      let!(:member_page) { create(:alchemy_page, name: "Member only", restricted: true, permitted_roles: %w[member]) }
      let!(:special_page) { create(:alchemy_page, name: "Special only", restricted: true, permitted_roles: %w[restricted_test]) }
      let!(:roleless_page) do
        build(:alchemy_page, name: "Roleless", restricted: true, permitted_roles: []).tap do |page|
          page.save!(validate: false)
        end
      end

      it "returns unrestricted pages and restricted pages matching a role" do
        result = Page.readable_by(user_with("member"))
        expect(result).to include(public_page, member_page)
        expect(result).to_not include(special_page, roleless_page)
      end

      it "matches any of the users roles" do
        result = Page.readable_by(user_with("member", "restricted_test"))
        expect(result).to include(public_page, member_page, special_page)
        expect(result).to_not include(roleless_page)
      end

      it "returns only unrestricted pages for a user without roles" do
        result = Page.readable_by(user_with)
        expect(result).to include(public_page)
        expect(result).to_not include(member_page, special_page, roleless_page)
      end

      it "returns only unrestricted pages for no user at all" do
        expect(Page.readable_by(nil)).to include(public_page)
        expect(Page.readable_by(nil)).to_not include(member_page, special_page, roleless_page)
      end

      it "matches whole role tokens only" do
        # `restricted` must not match the stored `restricted_test`
        expect(Page.readable_by(user_with("restricted"))).to_not include(special_page)
      end

      # The stored roles are matched with LIKE, so a role name must not be able
      # to act as a wildcard. A validation normally keeps roles configured, so
      # these store the roles raw to exercise the scope against values an
      # attacker might try to pass in directly.
      context "escaping LIKE wildcards in the queried role" do
        def restricted_page_storing(name, raw_roles)
          create(:alchemy_page, name: name, restricted: true, permitted_roles: %w[member]).tap do |page|
            page.update_column(:permitted_roles, raw_roles)
          end
        end

        it "treats an underscore as a literal, not a single character wildcard" do
          page = restricted_page_storing("Underscore", %w[ab])
          expect(Page.readable_by(user_with("a_"))).to_not include(page)
        end

        it "treats a percent sign as a literal, not a wildcard" do
          page = restricted_page_storing("Percent", %w[member])
          expect(Page.readable_by(user_with("%"))).to_not include(page)
        end

        it "still matches a role that legitimately contains an underscore" do
          page = restricted_page_storing("Real underscore", %w[restricted_test])
          expect(Page.readable_by(user_with("restricted_test"))).to include(page)
        end
      end
    end

    describe ".editable_by" do
      let!(:open_page) { create(:alchemy_page) }
      let!(:reserved_page) { create(:alchemy_page, page_layout: "reserved") }
      let!(:undefined_page) { create(:alchemy_page, page_layout: "undefined") }

      before do
        allow(PageDefinition).to receive(:all).and_wrap_original do |original|
          original.call + [PageDefinition.new(name: "reserved", editable_by: %w[freelancer admin])]
        end
      end

      it "returns all pages for a user with one of the roles" do
        user = build(:alchemy_dummy_user, alchemy_roles: %w[member freelancer])
        expect(Page.editable_by(user)).to include(open_page, reserved_page, undefined_page)
      end

      it "does not return reserved pages for a user with other roles" do
        user = build(:alchemy_dummy_user, :as_author)
        expect(Page.editable_by(user)).to include(open_page, undefined_page)
        expect(Page.editable_by(user)).to_not include(reserved_page)
      end

      it "does not return reserved pages for no user at all" do
        expect(Page.editable_by(nil)).to include(open_page)
        expect(Page.editable_by(nil)).to_not include(reserved_page)
      end
    end

    # InstanceMethods (a-z)

    describe "#available_element_definitions" do
      subject { page.available_element_definitions }

      let(:page) { create(:alchemy_page) }

      it "returns all element definitions of available elements" do
        expect(subject).to be_an(Array)
        expect(subject.map(&:name)).to include("header")
      end

      context "with unique elements already on page" do
        let!(:element) { create(:alchemy_element, :unique, page: page, page_version: page.draft_version) }

        it "does not return unique element definitions" do
          expect(subject.map(&:name)).to include("article")
          expect(subject.map(&:name)).not_to include("header")
        end

        it "does not mutate the element_definitions collection" do
          expect(page.element_definitions.map(&:name)).to include("header")
          subject
          expect(page.element_definitions.map(&:name)).to include("header")
        end
      end

      context "limited amount" do
        let(:page) { create(:alchemy_page, page_layout: "columns") }

        let!(:unique_element) do
          create(:alchemy_element, :unique, name: "unique_headline", page: page, page_version: page.draft_version)
        end

        let!(:element_1) { create(:alchemy_element, name: "column_headline", page: page, page_version: page.draft_version) }
        let!(:element_2) { create(:alchemy_element, name: "column_headline", page: page, page_version: page.draft_version) }
        let!(:element_3) { create(:alchemy_element, name: "column_headline", page: page, page_version: page.draft_version) }

        before do
          allow(Element).to receive(:definitions) do
            [
              ElementDefinition.new(
                name: "column_headline",
                amount: 3,
                ingredients: [
                  {
                    role: "headline",
                    type: "Text"
                  }
                ]
              ),
              ElementDefinition.new(
                name: "unique_headline",
                unique: true,
                amount: 3,
                ingredients: [
                  {
                    role: "headline",
                    type: "Text"
                  }
                ]
              )
            ]
          end
          allow(PageDefinition).to receive(:get) do
            Alchemy::PageDefinition.new(
              "name" => "columns",
              "elements" => ["column_headline", "unique_headline"],
              "autogenerate" => ["unique_headline", "column_headline", "column_headline", "column_headline"]
            )
          end
        end

        it "should be readable" do
          element = page.element_definitions_by_name("column_headline").first
          expect(element.amount).to be 3
        end

        it "should limit elements" do
          expect(subject.map(&:name)).not_to include("column_headline")
        end

        it "should be ignored if unique" do
          expect(subject.map(&:name)).not_to include("unique_headline")
        end

        it "does not mutate the element_definitions collection" do
          expect(page.element_definitions.map(&:name)).to include("column_headline")
          subject
          expect(page.element_definitions.map(&:name)).to include("column_headline")
        end
      end

      describe ".ransackable_attributes" do
        let(:auth_object) { double }

        subject { described_class.ransackable_attributes(auth_object) }

        it do
          is_expected.to contain_exactly(
            "page_layout",
            "updated_at",
            "urlname",
            "name"
          )
        end
      end

      describe ".ransackable_scopes" do
        let(:auth_object) { double }

        subject { described_class.ransackable_scopes(auth_object) }

        it do
          is_expected.to contain_exactly(
            :by_page_layout,
            :not_public,
            :restricted,
            :published,
            :contentpages,
            :from_current_site,
            :layoutpages,
            :searchables
          )
        end
      end
    end

    describe "#available_elements_within_current_scope" do
      let(:page) { create(:alchemy_page, page_layout: "columns") }
      let(:nestable_element) { create(:alchemy_element, :with_nestable_elements, page_version: page.draft_version) }
      let(:currently_available_elements) { page.available_elements_within_current_scope(nestable_element) }

      context "When unique element is already nested" do
        before do
          create(:alchemy_element, name: "slide", unique: true, page: page, page_version: page.draft_version, parent_element: nestable_element)
        end

        it "returns no available elements" do
          expect(currently_available_elements).to eq([])
        end
      end

      context "When unique element has not be nested" do
        it "returns available elements" do
          expect(currently_available_elements.map(&:name)).to include("slide")
        end
      end
    end

    describe "#available_element_names" do
      let(:page) { create(:alchemy_page) }

      it "returns all names of elements that could be placed on current page" do
        page.available_element_names == %w[header article]
      end
    end

    describe "#cache_version" do
      let(:page) { build(:alchemy_page) }

      around do |example|
        travel_to(Time.parse("2019-01-01 12:00:00 UTC")) do
          example.run
        end
      end

      context "last modified is a time object" do
        before do
          allow(page).to receive(:last_modified_at).and_return(1.day.ago)
        end

        it "returns a cache version string" do
          expect(page.cache_version).to eq("2018-12-31 13:00:00 +0100")
        end
      end

      context "last modified at is nil" do
        before do
          allow(page).to receive(:last_modified_at).and_return(nil)
        end

        it "returns a cache version string" do
          expect(page.cache_version).to be(nil)
        end
      end
    end

    describe "#last_modified_at" do
      let(:now) { Time.current }
      let(:yesterday) { Time.current - 1.day }
      let(:last_week) { Time.current - 1.week }

      let(:page) do
        build_stubbed(:alchemy_page, public_version: public_version, draft_version: draft_version, updated_at: yesterday)
      end

      let(:public_version) { build_stubbed(:alchemy_page_version, updated_at: last_week) }
      let(:draft_version) { build_stubbed(:alchemy_page_version, updated_at: now) }

      subject { page.last_modified_at }

      before do
        expect(Current).to receive(:preview_page).and_return(preview)
      end

      context "when current page rendered in preview mode" do
        let(:preview) { page }

        it "uses draft version's updated_at" do
          is_expected.to be_within(1.second).of(now)
        end
      end

      context "when current page not in preview mode" do
        let(:preview) { nil }

        it "uses public version's updated at" do
          is_expected.to be_within(1.second).of(last_week)
        end
      end

      context "if page has no public version" do
        let(:public_version) { nil }

        context "in preview mode" do
          let(:preview) { page }

          it "uses draft versions updated_at" do
            is_expected.to be_within(1.second).of(now)
          end

          context "if page has no draft version" do
            let(:draft_version) { nil }

            it "is nil" do
              is_expected.to be(nil)
            end
          end
        end

        context "not in preview mode" do
          let(:preview) { nil }

          it "is nil" do
            is_expected.to be(nil)
          end
        end
      end
    end

    describe "#draft_version" do
      subject(:draft_version) { page.draft_version }

      let(:page) { create(:alchemy_page) }

      let!(:draft_one) do
        Alchemy::PageVersion.create!(page: page).tap {
          _1.update_columns(updated_at: 2.days.ago)
        }
      end

      let!(:draft_two) do
        Alchemy::PageVersion.create!(page: page).tap {
          _1.update_columns(updated_at: 1.day.from_now)
        }
      end

      it "returns latest draft version" do
        page.reload
        expect(page.draft_version).to eq(draft_two)
      end
    end

    describe "#public_version" do
      subject(:public_version) { page.public_version }

      let(:page) { create(:alchemy_page) }

      context "with multiple published versions" do
        let!(:public_one) { Alchemy::PageVersion.create!(page: page, public_on: Date.yesterday) }
        let!(:public_two) { Alchemy::PageVersion.create!(page: page, public_on: Time.current) }

        it "returns latest published version" do
          is_expected.to eq(public_two)
        end
      end

      context "with a future public_on date" do
        let!(:schedule_version) { Alchemy::PageVersion.create!(page: page, public_on: 1.day.from_now) }

        it "returns the scheduled version" do
          is_expected.to eq(schedule_version)
        end
      end
    end

    describe "#all_elements" do
      let(:page) { create(:alchemy_page) }

      context "with no published version" do
        it "returns an empty active record collection" do
          expect(page.all_elements).to eq([])
        end
      end

      context "with published version" do
        let(:page) { create(:alchemy_page, :public) }
        let!(:element_1) { create(:alchemy_element, page: page, page_version: page.public_version) }
        let!(:element_2) { create(:alchemy_element, page: page, page_version: page.public_version) }
        let!(:element_3) { create(:alchemy_element, page: page, page_version: page.public_version) }

        before do
          element_3.move_to_top
        end

        it "returns a ordered active record collection of elements on that pages published version" do
          expect(page.all_elements).to eq([element_3, element_1, element_2])
        end

        context "with nestable elements" do
          let!(:nestable_element) do
            create(:alchemy_element, page: page, page_version: page.public_version)
          end

          let!(:nested_element) do
            create(:alchemy_element, name: "slide", parent_element: nestable_element, page: page, page_version: page.public_version)
          end

          it "contains nested elements of an element" do
            expect(page.all_elements).to include(nested_element)
          end
        end

        context "with hidden elements" do
          let(:hidden_element) { create(:alchemy_element, page: page, public: false, page_version: page.public_version) }

          it "contains hidden elements" do
            expect(page.all_elements).to include(hidden_element)
          end
        end

        context "with fixed elements" do
          let(:fixed_element) { create(:alchemy_element, page: page, fixed: true, page_version: page.public_version) }

          it "contains fixed elements" do
            expect(page.all_elements).to include(fixed_element)
          end
        end
      end
    end

    describe "#elements" do
      let(:page) { create(:alchemy_page) }

      context "with no published version" do
        it "returns an empty active record collection" do
          expect(page.all_elements).to eq([])
        end
      end

      context "with published version" do
        let(:page) { create(:alchemy_page, :public) }
        let!(:element_1) { create(:alchemy_element, page: page, page_version: page.public_version) }
        let!(:element_2) { create(:alchemy_element, page: page, page_version: page.public_version) }
        let!(:element_3) { create(:alchemy_element, page: page, page_version: page.public_version) }

        before do
          element_3.move_to_top
        end

        it "returns a ordered active record collection of top level elements on that page" do
          expect(page.elements).to eq([element_3, element_1, element_2])
        end

        context "with nestable elements" do
          let!(:nestable_element) do
            create(:alchemy_element, page: page, page_version: page.public_version)
          end

          let!(:nested_element) do
            create(:alchemy_element, name: "slide", parent_element: nestable_element, page: page, page_version: page.public_version)
          end

          it "does not contain nested elements of an element" do
            expect(nestable_element.nested_elements).to_not be_empty
            expect(page.elements).to_not include(nestable_element.nested_elements)
          end
        end

        context "with hidden elements" do
          let(:hidden_element) { create(:alchemy_element, page: page, public: false, page_version: page.public_version) }

          it "does not contain hidden elements" do
            expect(page.elements).to_not include(hidden_element)
          end
        end
      end
    end

    describe "#fixed_elements" do
      let(:page) { create(:alchemy_page) }

      context "with no published version" do
        it "returns an empty active record collection" do
          expect(page.all_elements).to eq([])
        end
      end

      context "with published version" do
        let(:page) { create(:alchemy_page, :public) }
        let!(:element_1) { create(:alchemy_element, fixed: true, page: page, page_version: page.public_version) }
        let!(:element_2) { create(:alchemy_element, fixed: true, page: page, page_version: page.public_version) }
        let!(:element_3) { create(:alchemy_element, fixed: true, page: page, page_version: page.public_version) }

        before do
          element_3.move_to_top
        end

        it "returns a ordered active record collection of fixed elements on that page" do
          expect(page.fixed_elements).to eq([element_3, element_1, element_2])
        end

        context "with hidden fixed elements" do
          let(:hidden_element) { create(:alchemy_element, page: page, fixed: true, public: false, page_version: page.public_version) }

          it "does not contain hidden fixed elements" do
            expect(page.fixed_elements).to_not include(hidden_element)
          end
        end
      end
    end

    describe "#element_definitions" do
      let(:page) { build_stubbed(:alchemy_page) }

      subject { page.element_definitions.map(&:name) }

      before do
        expect(Element).to receive(:definitions) do
          [
            ElementDefinition.new(name: "article"),
            ElementDefinition.new(name: "header")
          ]
        end
      end

      it "returns all element definitions that could be placed on current page" do
        is_expected.to match_array(["article", "header"])
      end
    end

    describe "#descendent_element_definitions" do
      let(:page) { build_stubbed(:alchemy_page, page_layout: "standard") }

      subject(:descendent_element_definitions) { page.descendent_element_definitions }

      it "returns all element definitions from nestable element definitions" do
        definitions = descendent_element_definitions.map(&:name)
        expect(definitions).to eq(["slide"])
      end

      context "with nestable element being defined on multiple elements" do
        before do
          expect(page).to receive(:element_definition_names) do
            %w[slider gallery]
          end
          expect(Element).to receive(:definitions).at_least(:once) do
            [
              ElementDefinition.new(name: "slider", nestable_elements: %w[slide]),
              ElementDefinition.new(name: "gallery", nestable_elements: %w[slide]),
              ElementDefinition.new(name: "slide")
            ]
          end
        end

        it "only includes the definition once" do
          definitions = descendent_element_definitions.map(&:name)
          expect(definitions).to eq(["slide"])
        end
      end
    end

    describe "#element_definitions_by_name" do
      let(:page) { build_stubbed(:alchemy_page, :public) }

      context "with no name given" do
        it "returns empty array" do
          expect(page.element_definitions_by_name(nil)).to eq([])
        end
      end

      context "with 'all' passed as name" do
        it "returns all element definitions" do
          expect(Element).to receive(:definitions)
          page.element_definitions_by_name("all")
        end
      end

      context "with :all passed as name" do
        it "returns all element definitions" do
          expect(Element).to receive(:definitions)
          page.element_definitions_by_name(:all)
        end
      end
    end

    describe "#element_definition_names" do
      let(:page) { build_stubbed(:alchemy_page, :public) }

      subject { page.element_definition_names }

      before do
        allow(page).to receive(:definition) { page_definition }
      end

      context "with elements assigned in page definition" do
        let(:page_definition) do
          Alchemy::PageDefinition.new(name: "foo", elements: %w[article])
        end

        it "returns an array of the page's element names" do
          is_expected.to eq %w[article]
        end
      end

      context "without elements assigned in page definition" do
        let(:page_definition) { Alchemy::PageDefinition.new }

        it { is_expected.to eq([]) }
      end
    end

    describe "#find_elements" do
      subject { page.find_elements(options) }

      let(:page) { create(:alchemy_page, :public) }
      let(:options) { {} }
      let(:finder) { instance_double(Alchemy::ElementsFinder) }

      it "passes public_version and all options to elements finder" do
        expect(Alchemy::ElementsFinder).to receive(:new).with(options) { finder }
        expect(finder).to receive(:elements).with(page_version: page.public_version)
        subject
      end

      context "with a custom finder given in options" do
        let(:options) do
          {finder: CustomNewsElementsFinder.new}
        end

        it "uses that to load elements to render" do
          expect(subject.map(&:name)).to eq(["news"])
        end
      end
    end

    describe "#first_public_child" do
      before do
        create :alchemy_page,
          name: "First child",
          language: language,
          parent: language_root
      end

      context "with existing public child" do
        let!(:first_public_child) do
          create :alchemy_page, :public,
            name: "First public child",
            language: language,
            parent: language_root
        end

        it "should return first_public_child" do
          expect(language_root.first_public_child).to eq(first_public_child)
        end
      end

      it "should return nil if no public child exists" do
        expect(language_root.first_public_child).to eq(nil)
      end
    end

    context "folding" do
      let(:user) { create(:alchemy_dummy_user) }

      describe "#fold!" do
        context "with folded status set to true" do
          it "should create a folded page for user" do
            public_page.fold!(user.id, true)
            expect(public_page.folded_pages.first.user_id).to eq(user.id)
          end
        end
      end

      describe "#folded?" do
        subject { page.folded?(user.id) }

        let(:page) { create(:alchemy_page) }

        context "if folded_pages association is loaded" do
          before do
            expect(page.folded_pages).to receive(:loaded?).and_return(true)
          end

          it "queries the database" do
            expect(page.folded_pages).to receive(:any?)
            subject
          end
        end

        context "if folded_pages association is not loaded" do
          before do
            expect(page.folded_pages).to receive(:loaded?).and_return(false)
          end

          it "queries the database" do
            expect(page.folded_pages).to receive(:where).with(user_id: user.id, folded: true).and_return([])
            subject
          end
        end

        context "if page is folded" do
          let!(:folded_page) do
            Alchemy::FoldedPage.create!(page: page, user: user, folded: true)
          end

          it "should return true" do
            is_expected.to eq(true)
          end
        end

        context "if page is not folded" do
          it "should return false" do
            is_expected.to eq(false)
          end
        end
      end
    end

    describe "#get_language_root" do
      before { language_root }
      subject { public_page.get_language_root }

      it "returns the language root page" do
        is_expected.to eq language_root
      end
    end

    describe "#copy_children_to" do
      subject { source_page.copy_children_to new_parent }

      let(:source_page) do
        create(
          :alchemy_page,
          :public,
          children: [
            build(:alchemy_page),
            build(:alchemy_page, name: "child with children", children: [build(:alchemy_page)])
          ]
        )
      end

      let(:new_parent) { create :alchemy_page, :public }

      it "copies children and their descendents under new_parent" do
        expect { subject }.to change { new_parent.children.count }.from(0).to 2

        source_page.children.each do |child|
          expect(new_parent.children.where(name: child.name).count).to eq 1
        end

        source_page_grandchildren = source_page.children.find_by(name: "child with children").children
        new_parent_grandchildren = new_parent.children.find_by(name: "child with children").children

        source_page_grandchildren.each do |grandchild|
          expect(new_parent_grandchildren.where(name: grandchild.name).count).to eq 1
        end
      end

      context "when copying to a new_parent in a different language tree" do
        let(:new_parent) { create :alchemy_page, :public, language: klingon }

        it "copies children and their descendents under new_parent" do
          expect { subject }.to change { new_parent.children.count }.from(0).to 2

          source_page.children.each do |child|
            expect(new_parent.children.where(name: child.name).count).to eq 1
          end

          source_page_grandchildren = source_page.children.find_by(name: "child with children").children
          new_parent_grandchildren = new_parent.children.find_by(name: "child with children").children

          source_page_grandchildren.each do |grandchild|
            expect(new_parent_grandchildren.where(name: grandchild.name).count).to eq 1
          end
        end
      end
    end

    describe "#definition" do
      context "if the page layout could not be found in the definition file" do
        let(:page) { build_stubbed(:alchemy_page, page_layout: "notexisting") }

        it "it logs a warning." do
          expect(Alchemy::Logger).to receive(:warn)
          page.definition
        end

        it "it returns empty definition." do
          expect(page.definition).to be_an(Alchemy::PageDefinition)
          expect(page.definition.name).to be_nil
        end
      end

      context "for a page with existing definition" do
        let(:page) { build_stubbed(:alchemy_page) }

        it "it returns the page layout definition." do
          expect(page.definition.name).to eq("standard")
        end
      end
    end

    describe "#lock_to!" do
      let(:page) { create(:alchemy_page) }
      let(:user) { mock_model("DummyUser") }

      it "sets locked_at timestamp" do
        page.lock_to!(user)
        page.reload
        expect(page.locked_at?).to be(true)
        expect(page.locked_at).to be_a(Time)
      end

      it "does not update the updated_at " do
        expect { page.lock_to!(user) }.to_not change(page, :updated_at)
      end

      it "sets locked_by to the users id" do
        page.lock_to!(user)
        page.reload
        expect(page.locked_by).to eq(user.id)
      end
    end

    describe "#copy_and_paste" do
      let(:source) { create(:alchemy_page) }
      let(:new_parent) { create(:alchemy_page) }
      let(:page_name) { "Pagename (pasted)" }

      subject { Page.copy_and_paste(source, new_parent, page_name) }

      it "should copy the source page with the given name to the new parent" do
        expect(subject.name).to eq(page_name)
      end

      it "should return the copied page" do
        expect(subject).to be_a(Alchemy::Page)
      end

      context "if source page has children" do
        let(:child_page) { create(:alchemy_page) }
        let(:source) { create(:alchemy_page, children: [child_page]) }

        it "should also copy and paste the children" do
          expect(subject.children.length).to eq(1)
        end
      end

      context "if the source page has no parent (global page)" do
        let(:source) { create(:alchemy_page, layoutpage: true, parent_id: nil) }
        let(:new_parent) { nil }

        it "copies the source page with the given name" do
          expect(subject.name).to eq(page_name)
        end
      end
    end

    context "previous and next." do
      let(:center_page) { create(:alchemy_page, :public, name: "Center Page") }
      let(:next_page) { create(:alchemy_page, :public, name: "Next Page") }
      let(:non_public_page) { create(:alchemy_page, name: "Not public Page") }
      let(:restricted_page) { create(:alchemy_page, :restricted, :public) }

      before do
        public_page
        restricted_page
        non_public_page
        center_page
        next_page
      end

      describe "#previous" do
        it "should return the previous page on the same level" do
          expect(center_page.previous).to eq(public_page)
          expect(next_page.previous).to eq(center_page)
        end

        context "no previous page on same level present" do
          it "should return nil" do
            expect(public_page.previous).to be_nil
          end
        end

        context "with options restricted" do
          context "set to true" do
            it "returns previous restricted page" do
              expect(center_page.previous(restricted: true)).to eq(restricted_page)
            end
          end

          context "set to false" do
            it "skips restricted page" do
              expect(center_page.previous(restricted: false)).to eq(public_page)
            end
          end
        end

        context "with options public" do
          context "set to true" do
            it "returns previous public page" do
              expect(center_page.previous(public: true)).to eq(public_page)
            end
          end

          context "set to false" do
            it "skips public page" do
              expect(center_page.previous(public: false)).to eq(non_public_page)
            end
          end
        end
      end

      describe "#next" do
        it "should return the next page on the same level" do
          expect(center_page.next).to eq(next_page)
        end

        context "no next page on same level present" do
          it "should return nil" do
            expect(next_page.next).to be_nil
          end
        end
      end
    end

    describe "#editable_by?" do
      subject { page.editable_by?(user) }

      let(:user) { mock_model("DummyUser") }
      let(:page) { create(:alchemy_page) }

      context "template defines one alchemy role" do
        before do
          allow(page).to receive(:definition) do
            PageDefinition.new(name: "limited", editable_by: ["freelancer"])
          end
        end

        context "user has matching alchemy role" do
          before do
            allow(user).to receive(:alchemy_roles).at_least(:once) { ["freelancer"] }
          end

          it { is_expected.to be(true) }
        end
        context "user has a different alchemy role" do
          before do
            allow(user).to receive(:alchemy_roles).at_least(:once) { ["editor"] }
          end

          it { is_expected.to be(false) }
        end
      end

      context "template defines multiple alchemy roles" do
        before do
          allow(page).to receive(:definition) do
            PageDefinition.new(name: "limited", editable_by: ["freelancer", "admin"])
          end
        end

        context "user has matching alchemy role" do
          before do
            allow(user).to receive(:alchemy_roles).at_least(:once) { ["freelancer", "member"] }
          end

          it { is_expected.to be(true) }
        end
        context "user has a different alchemy role" do
          before do
            allow(user).to receive(:alchemy_roles).at_least(:once) { ["editor", "leader"] }
          end

          it { is_expected.to be(false) }
        end
      end

      context "template has no alchemy role defined" do
        before do
          allow(page).to receive(:definition).and_return(PageDefinition.new)
        end

        context "user has matching alchemy role" do
          before do
            allow(user).to receive(:alchemy_roles).at_least(:once) { ["freelancer", "member"] }
          end

          it { is_expected.to be(true) }
        end
      end
    end

    describe "permitted_roles validation" do
      context "on a restricted page" do
        let(:page) { build(:alchemy_page, restricted: true) }

        it "is valid with at least one role" do
          page.permitted_roles = %w[member]
          expect(page).to be_valid
        end

        it "is invalid without any role" do
          page.permitted_roles = []
          expect(page).to_not be_valid
          expect(page.errors[:permitted_roles]).to be_present
        end
      end

      context "on an unrestricted page" do
        let(:page) { build(:alchemy_page, restricted: false) }

        it "is valid without any role" do
          page.permitted_roles = []
          expect(page).to be_valid
        end

        it "is valid with the default role if it is not configured" do
          stub_alchemy_config(user_roles: %w[editor admin])
          expect(page).to be_valid
        end
      end

      context "with a role that is not configured" do
        let(:page) { build(:alchemy_page, restricted: true) }

        it "is invalid and names the unknown roles" do
          page.permitted_roles = %w[member media_user]
          expect(page).to_not be_valid
          expect(page.errors[:permitted_roles]).to include(
            "contains roles that are not configured: media_user"
          )
        end
      end
    end

    describe "#permitted_roles" do
      it "defaults to the member role" do
        expect(Alchemy::Page.new.permitted_roles).to eq(%w[member])
      end

      it "returns the stored roles as an array" do
        page = Alchemy::Page.new(permitted_roles: %w[member restricted_test])
        expect(page.permitted_roles).to eq(%w[member restricted_test])
      end

      it "returns an empty array if no roles are stored" do
        expect(Alchemy::Page.new(permitted_roles: nil).permitted_roles).to eq([])
      end
    end

    describe "#permitted_roles=" do
      let(:page) { Alchemy::Page.new }

      it "stores an array of role names" do
        page.permitted_roles = %w[member restricted_test]
        expect(page.permitted_roles).to eq(%w[member restricted_test])
      end

      it "ignores blank entries" do
        page.permitted_roles = ["", "member"]
        expect(page.permitted_roles).to eq(%w[member])
      end

      it "keeps roles that are not configured, so a validation can reject them" do
        page.permitted_roles = %w[member media_user]
        expect(page.permitted_roles).to eq(%w[member media_user])
      end
    end

    describe "#readable_by?" do
      subject { page.readable_by?(user) }

      let(:user) { mock_model("DummyUser", alchemy_roles: %w[member]) }

      context "for an unrestricted page" do
        let(:page) { build(:alchemy_page, restricted: false, permitted_roles: []) }

        it { is_expected.to be(true) }
      end

      context "for a restricted page the user has a role for" do
        let(:page) { build(:alchemy_page, restricted: true, permitted_roles: %w[member]) }

        it { is_expected.to be(true) }
      end

      context "for a restricted page the user has no role for" do
        let(:page) { build(:alchemy_page, restricted: true, permitted_roles: %w[restricted_test]) }

        it { is_expected.to be(false) }
      end

      context "for a restricted page without any role" do
        let(:page) { build(:alchemy_page, restricted: true, permitted_roles: []) }

        it { is_expected.to be(false) }
      end

      context "for a user without roles" do
        let(:user) { mock_model("DummyUser", alchemy_roles: nil) }
        let(:page) { build(:alchemy_page, restricted: true) }

        it { is_expected.to be(false) }
      end

      context "without a user" do
        let(:user) { nil }
        let(:page) { build(:alchemy_page, restricted: true) }

        it { is_expected.to be(false) }
      end
    end

    describe "#public_on=" do
      let(:time) { 1.hour.ago }

      subject { page.public_on = time }

      context "when there is a public version" do
        let(:page) { build(:alchemy_page, :public) }

        it "sets public_on on the public version" do
          subject
          expect(page.public_version.public_on).to be_within(1.second).of(time)
        end

        context "when the page is persisted" do
          let(:page) { create(:alchemy_page, :public) }

          it "sets public_on on the public version" do
            page.update(public_on: time)
            expect(page.reload.public_version.public_on).to be_within(1.second).of(time)
          end
        end

        context "and the time is nil" do
          let(:page) { build(:alchemy_page, :public) }
          let(:time) { nil }

          it "destroys the public version" do
            expect(page.public_version).to be
            subject
            expect(page.public_version).not_to be
          end
        end

        context "and the time is empty string" do
          let(:page) { build(:alchemy_page, :public) }
          let(:time) { "" }

          it "destroys the public version" do
            expect(page.public_version).to be
            subject
            expect(page.public_version).not_to be
          end
        end
      end

      context "when there is no public version" do
        let(:page) { build(:alchemy_page) }

        it "builds a public version and sets public_on on it" do
          subject
          expect(page.versions.last).to be
          expect(page.versions.last.public_on).to be_within(1.second).of(time)
        end

        context "and the time is empty string" do
          let(:time) { "" }
          let!(:page) { create(:alchemy_page) }

          it "does not build a new version" do
            expect { subject }.to_not change(page.versions, :length)
          end
        end
      end
    end

    describe "#public_on" do
      subject(:public_on) { page.public_on }

      context "when is fixed attribute" do
        let(:page) do
          create(:alchemy_page, page_layout: "readonly")
        end

        it "returns the fixed value" do
          is_expected.to eq(nil)
        end
      end

      context "when is not fixed attribute" do
        let(:page) do
          create(:alchemy_page, page_layout: "standard", public_on: "2016-11-01")
        end

        it "returns value" do
          is_expected.to eq(Time.zone.parse("2016-11-01"))
        end
      end
    end

    describe "#public_until" do
      subject(:public_until) { page.public_until }

      context "when is fixed attribute" do
        let(:page) do
          create(:alchemy_page, page_layout: "readonly")
        end

        it "returns the fixed value" do
          is_expected.to eq(nil)
        end
      end

      context "when is not fixed attribute" do
        let(:page) do
          create(:alchemy_page, public_version:)
        end

        context "and a public version is available" do
          let(:public_version) do
            create(:alchemy_page_version, public_on: Time.current, public_until: 1.day.from_now)
          end

          it "returns public_until from public version" do
            is_expected.to be_within(1.second).of(public_version.public_until)
          end
        end

        context "and a public version is not available" do
          let(:public_version) do
            create(:alchemy_page_version, public_until: 1.day.ago)
          end

          it { is_expected.to be_nil }
        end
      end
    end

    describe "#public?" do
      subject { page.public? }

      context "when public version is not present" do
        let(:page) { create(:alchemy_page) }

        it { is_expected.to be(false) }
      end

      context "when public version is present" do
        let(:page) { create(:alchemy_page, :public) }

        context "that is public" do
          it { is_expected.to be(true) }
        end

        context "that is not public" do
          before do
            expect(page.public_version).to receive(:public?) { false }
          end

          it { is_expected.to be(false) }
        end
      end

      context "when language is not public" do
        let(:language) { create(:alchemy_language, public: false, default: false) }
        let(:page) { create(:alchemy_page, :public, language: language) }

        it { is_expected.to be(false) }
      end
    end

    describe "#scheduled?" do
      subject { page.scheduled? }

      context "when public version is not present" do
        let(:page) { create(:alchemy_page) }

        it { is_expected.to be(false) }
      end

      context "when public version is present" do
        let(:page) { create(:alchemy_page) }

        context "that is scheduled" do
          let!(:scheduled) { create(:alchemy_page_version, page: page, public_on: 2.days.from_now) }

          it { is_expected.to be(true) }
        end

        context "that is not scheduled" do
          let!(:scheduled) { create(:alchemy_page_version, page: page, public_on: nil) }

          it { is_expected.to be(false) }
        end
      end
    end

    describe "#publish!" do
      let(:page) { create(:alchemy_page) }

      it "enqueues a Alchemy::PublishPageJob" do
        expect { page.publish! }.to have_enqueued_job(Alchemy::PublishPageJob)
      end
    end

    describe "#has_unpublished_changes?" do
      context "when page has no public version" do
        let(:page) { create(:alchemy_page) }

        it "returns true" do
          expect(page.has_unpublished_changes?).to be true
        end
      end

      context "when page has a public version" do
        let(:page) { create(:alchemy_page, :public) }

        context "when draft is newer than public version" do
          before do
            page.draft_version.update_column(:updated_at, 1.minute.from_now)
          end

          it "returns true" do
            expect(page.has_unpublished_changes?).to be true
          end
        end

        context "when public version is current" do
          before do
            page.update_column(:published_at, 1.minute.from_now)
          end

          it "returns false" do
            expect(page.has_unpublished_changes?).to be false
          end
        end

        context "when the public version got touched after the draft was edited" do
          before do
            page.draft_version.update_column(:updated_at, 1.minute.from_now)
            page.public_version.update_column(:updated_at, 2.minutes.from_now)
          end

          it "returns true" do
            expect(page.has_unpublished_changes?).to be true
          end
        end

        context "when page has no published_at" do
          before do
            page.update_column(:published_at, nil)
            page.draft_version.update_column(:updated_at, 1.minute.from_now)
          end

          it "compares against the public version" do
            expect(page.has_unpublished_changes?).to be true
          end
        end
      end
    end

    describe "#set_language" do
      let(:default_language) { build(:alchemy_language, code: "es") }
      let(:page) { build(:alchemy_page, parent: parent) }

      subject { page }

      context "parent has a language" do
        let(:parent) { create(:alchemy_page, language: default_language, language_id: default_language.id, language_code: default_language.code) }

        before do
          page.send(:set_language)
        end

        describe "#language_id" do
          subject { page.language_id }

          it { is_expected.to eq(parent.language_id) }
        end
      end

      context "parent has no language" do
        let(:parent) { build(:alchemy_page, language: nil, language_id: nil, language_code: nil) }

        before do
          expect(Current).to receive(:language).twice { default_language }
          page.send(:set_language)
        end

        describe "#language_id" do
          subject { page.language_id }

          it { is_expected.to eq(default_language.id) }
        end
      end
    end

    describe "#unlock!" do
      let(:page) { create(:alchemy_page, :locked) }

      before do
        allow(page).to receive(:save).and_return(true)
      end

      it "should set the locked status to false" do
        page.unlock!
        page.reload
        expect(page.locked?).to eq(false)
      end

      it "should not update the timestamps " do
        expect { page.unlock! }.to_not change(page, :updated_at)
      end

      it "should set locked_by to nil" do
        page.unlock!
        page.reload
        expect(page.locked_by).to eq(nil)
      end

      it "sets current preview to nil" do
        Current.preview_page = page
        page.unlock!
        expect(Current.preview_page).to be_nil
      end
    end

    context "urlname updating" do
      let(:parentparent) { create(:alchemy_page, name: "parentparent") }
      let(:parent) { create(:alchemy_page, parent: parentparent, name: "parent") }
      let(:page) { create(:alchemy_page, parent: parent, name: "page") }
      let(:language_root) { parentparent.parent }

      it "should store all parents urlnames delimited by slash" do
        expect(page.urlname).to eq("parentparent/parent/page")
      end

      it "should not include the language root page" do
        expect(page.urlname).not_to match(/startseite/)
      end

      context "after changing page's urlname" do
        it "updates urlnames of descendants" do
          page
          parentparent.urlname = "new-urlname"
          parentparent.save!
          page.reload
          expect(page.urlname).to eq("new-urlname/parent/page")
        end

        it "should create a legacy url" do
          allow(page).to receive(:slug).and_return("foo")
          page.update_urlname!
          expect(page.legacy_urls).not_to be_empty
          expect(page.legacy_urls.pluck(:urlname)).to include("parentparent/parent/page")
        end
      end

      context "with a page layout that has a wildcard_url" do
        let(:parent) { create(:alchemy_page, name: "Products") }
        let(:pattern_page) { create(:alchemy_page, parent: parent, name: "Product Details", page_layout: "page_with_wildcard_url") }

        it "uses the wildcard_url pattern instead of the page name" do
          expect(pattern_page.urlname).to eq("products/:slug")
        end

        it "uses the wildcard_url pattern as slug" do
          expect(pattern_page.slug).to eq(":slug")
        end

        context "with a child page under a wildcard_url page" do
          let(:child) { create(:alchemy_page, parent: pattern_page, name: "Comments") }

          it "includes the parent's wildcard_url pattern in the path" do
            expect(child.urlname).to eq("products/:slug/comments")
          end
        end
      end

      context "with conflicting wildcard param keys across layouts" do
        let(:parent) { create(:alchemy_page, name: "Items") }

        before do
          PageDefinition.add(
            name: "conflicting_layout",
            wildcard_url: ":slug"
          )
        end

        after { PageDefinition.reset! }

        it "is invalid when another layout already uses the same param key" do
          page = build(:alchemy_page, parent: parent, name: "Item", page_layout: "conflicting_layout")
          expect(page).not_to be_valid
          expect(page.errors[:page_layout]).to include(
            a_string_matching(/param ":slug".*"page_with_wildcard_url"/)
          )
        end
      end

      context "with the same wildcard layout under different parents" do
        let(:parent_a) { create(:alchemy_page, name: "Section A") }
        let(:parent_b) { create(:alchemy_page, name: "Section B") }

        it "allows creating pages with the same layout" do
          create(:alchemy_page, parent: parent_a, name: "Detail A", page_layout: "page_with_wildcard_url")
          page_b = build(:alchemy_page, parent: parent_b, name: "Detail B", page_layout: "page_with_wildcard_url")
          expect(page_b).to be_valid
        end
      end

      context "if new urlname exists as a legacy url" do
        it "will delete obsolete legacy_urls" do
          expect(page.urlname).to eq("parentparent/parent/page")
          page.update!(urlname: "other-name")
          expect(page.legacy_urls.pluck(:urlname)).to include("parentparent/parent/page")
          page.update!(urlname: "page")
          expect(page.legacy_urls.pluck(:urlname)).to include("parentparent/parent/other-name")
          expect(page.urlname).to eq("parentparent/parent/page")
          expect(page.legacy_urls.pluck(:urlname)).not_to include("parentparent/parent/page")
        end
      end
    end

    describe "#cache_control" do
      subject { page.cache_control }

      let(:page) { build(:alchemy_page, :public, page_layout: "standard") }

      it "returns the layout's CacheControl for a public page" do
        expect(subject).to be_a(Alchemy::CacheControl)
        expect(subject.max_age).to eq(60)
        expect(subject.public?).to be(true)
      end

      context "when the layout disables caching" do
        let(:page) { build(:alchemy_page, :public, page_layout: "contact") }

        it "is no_store" do
          expect(subject.no_store?).to be(true)
        end
      end

      context "when the layout is a search results page" do
        let(:page) { build(:alchemy_page, :public, page_layout: "search") }

        it "is no_store" do
          expect(subject.no_store?).to be(true)
        end
      end

      context "when the page is restricted" do
        before { allow(page).to receive(:restricted?) { true } }

        context "and the layout uses the default cache setting" do
          let(:page) { build(:alchemy_page, :public, page_layout: "everything") }

          it "is no_store (restricted default is never cached)" do
            expect(subject.no_store?).to be(true)
          end
        end

        context "and the layout explicitly configures caching" do
          let(:page) { build(:alchemy_page, :public, page_layout: "standard") }

          it "downgrades public to private" do
            expect(subject.private?).to be(true)
            expect(subject.max_age).to eq(60)
          end
        end
      end

      context "with a published element that tightens caching" do
        around do |example|
          Alchemy::ElementDefinition.add({"name" => "private_element", "page_cache" => {"visibility" => "private"}})
          Alchemy::PageDefinition.add({"name" => "with_private_element", "cache" => 3600, "elements" => ["private_element"]})
          example.run
        ensure
          Alchemy::ElementDefinition.reset!
          Alchemy::PageDefinition.reset!
        end

        let(:page) { create(:alchemy_page, :public, page_layout: "with_private_element") }

        it "combines to the most restrictive (private, layout max_age)" do
          create(:alchemy_element, name: "private_element", page_version: page.public_version)

          expect(page.cache_control.private?).to be(true)
          expect(page.cache_control.max_age).to eq(3600)
        end
      end
    end

    describe "#cache_page?" do
      let(:page) { build(:alchemy_page, :public, page_layout: "news") }

      subject { page.cache_page? }

      it "returns true when page is public" do
        expect(subject).to be(true)
      end

      context "when the page layout is set to cache = false" do
        let(:page) { build(:alchemy_page, :public, page_layout: "contact") }

        it "returns false" do
          expect(subject).to be(false)
        end
      end

      context "when the page layout is set to searchresults = true" do
        let(:page) { build(:alchemy_page, :public, page_layout: "contact") }

        it "returns false" do
          expect(subject).to be(false)
        end
      end
    end

    describe "#expiration_time" do
      subject { page.expiration_time }

      let(:page) { build(:alchemy_page, :public, page_layout: "standard") }

      context "if cache is disabled" do
        before do
          allow(page).to receive(:cache_page?).and_return(false)
        end

        it "sets it to zero" do
          is_expected.to eq(0)
        end
      end

      context "if cache is set to a number on page layout" do
        it "uses this value" do
          is_expected.to eq(60)
        end
      end

      context "if cache is left blank" do
        let(:page) { build(:alchemy_page, :public, page_layout: "everything") }

        before do
          allow(Alchemy.config.page_cache).to receive(:max_age).and_return(3600)
        end

        it "uses configured value" do
          is_expected.to eq(3600)
        end
      end
    end

    describe "#slug" do
      context "with parents path saved in urlname" do
        let(:page) { build(:alchemy_page, urlname: "root/parent/my-name") }

        it "should return the last part of the urlname" do
          expect(page.slug).to eq("my-name")
        end
      end

      context "with single urlname" do
        let(:page) { build(:alchemy_page, urlname: "my-name") }

        it "should return the last part of the urlname" do
          expect(page.slug).to eq("my-name")
        end
      end

      context "with nil as urlname" do
        let(:page) { build(:alchemy_page, urlname: nil) }

        it "should return nil" do
          expect(page.slug).to be_nil
        end
      end

      context "with a page layout that has a wildcard_url" do
        let(:page) { build(:alchemy_page, page_layout: "page_with_wildcard_url", urlname: "products/:slug") }

        it "returns the wildcard_url pattern" do
          expect(page.slug).to eq(":slug")
        end
      end
    end

    context "page status methods" do
      let(:page) do
        build(:alchemy_page, :public, restricted: false)
      end

      describe "#status" do
        it "returns a combined status hash" do
          expect(page.status).to eq({public: true, restricted: false, locked: false, scheduled: false})
        end
      end

      describe "#status_title" do
        it "returns a translated status string for public status" do
          expect(page.status_title(:public)).to eq("online")
        end

        it "returns a translated status string for locked status" do
          expect(page.status_title(:locked)).to eq("")
        end

        it "returns a translated status string for restricted status" do
          expect(page.status_title(:restricted)).to eq("accessible")
        end
      end

      describe "#status_message" do
        it "returns a translated status string for public status" do
          expect(page.status_message(:public)).to eq("Page is available online.")
        end

        it "returns a translated status string for locked status" do
          expect(page.status_message(:locked)).to eq("")
        end

        it "returns a translated status string for restricted status" do
          expect(page.status_message(:restricted)).to eq("Page is accessible by all visitors.")
        end

        it "returns a translated status string for scheduled status" do
          expect(page.status_message(:scheduled)).to eq("")
        end

        context "with a page that is scheduled to be public in the future" do
          let(:page) do
            create(:alchemy_page, :public, public_on: 2.days.from_now)
          end

          it "returns a translated status string for scheduled status" do
            expect(page.status_message(:scheduled)).to match(/Page is visible from/)
          end
        end

        context "with a page that is scheduled to be unpbulic in the future" do
          let(:page) do
            create(:alchemy_page, :public, public_until: 2.days.from_now)
          end

          it "returns a translated status string for scheduled status" do
            expect(page.status_message(:scheduled)).to match(/Page is visible until/)
          end
        end
      end
    end

    describe "page editor methods" do
      let(:user) { create(:alchemy_dummy_user, :as_editor) }

      describe "#creator" do
        let(:page) { Page.new(creator: user) }
        subject(:creator) { page.creator }

        it "returns the user that created the page" do
          is_expected.to eq(user)
        end

        it "uses the primary key defined on user class" do
          expect(Alchemy.config.user_class).to receive(:primary_key).at_least(:once) { "id" }
          subject
        end
      end

      describe "#updater" do
        let(:page) { Page.new(updater: user) }
        subject(:updater) { page.updater }

        it "returns the user that updated the page" do
          is_expected.to eq(user)
        end

        it "uses the primary key defined on user class" do
          expect(Alchemy.config.user_class).to receive(:primary_key).at_least(:once) { "id" }
          subject
        end
      end

      describe "#locker" do
        let(:page) { Page.new(locker: user) }
        subject(:locker) { page.locker }

        it "returns the user that updated the page" do
          is_expected.to eq(user)
        end

        it "uses the primary key defined on user class" do
          expect(Alchemy.config.user_class).to receive(:primary_key).at_least(:once) { "id" }
          subject
        end
      end

      context "with user class having a alchemy_display_name accessor" do
        let(:user) { build(:alchemy_dummy_user, name: "Paul Page") }

        describe "#creator_name" do
          let(:page) { Page.new(creator: user) }

          it "returns the name of the creator" do
            expect(page.creator_name).to eq("Paul Page")
          end
        end

        describe "#updater_name" do
          let(:page) { Page.new(updater: user) }

          it "returns the name of the updater" do
            expect(page.updater_name).to eq("Paul Page")
          end
        end

        describe "#locker_name" do
          let(:page) { Page.new(locker: user) }

          it "returns the name of the current page editor" do
            expect(page.locker_name).to eq("Paul Page")
          end
        end
      end

      context "with user class returning nil for alchemy_display_name" do
        let(:user) { Alchemy.config.user_class.new }

        describe "#creator_name" do
          let(:page) { Page.new(creator: user) }

          it "returns unknown" do
            expect(page.creator_name).to eq("unknown")
          end
        end

        describe "#updater_name" do
          let(:page) { Page.new(updater: user) }

          it "returns unknown" do
            expect(page.updater_name).to eq("unknown")
          end
        end

        describe "#locker_name" do
          let(:page) { Page.new(locker: user) }

          it "returns unknown" do
            expect(page.locker_name).to eq("unknown")
          end
        end
      end

      context "with user class not responding to alchemy_display_name" do
        let(:user) { Alchemy.config.user_class.new }

        before do
          expect(user).to receive(:respond_to?).with(:alchemy_display_name) { false }
        end

        describe "#creator_name" do
          let(:page) { Page.new(creator: user) }

          it "returns unknown" do
            expect(page.creator_name).to eq("unknown")
          end
        end

        describe "#updater_name" do
          let(:page) { Page.new(updater: user) }

          it "returns unknown" do
            expect(page.updater_name).to eq("unknown")
          end
        end

        describe "#locker_name" do
          let(:page) { Page.new(locker: user) }

          it "returns unknown" do
            expect(page.locker_name).to eq("unknown")
          end
        end
      end
    end

    describe "#layout_partial_name" do
      let(:page) { Page.new(page_layout: "Standard Page") }

      it "returns a partial renderer compatible name" do
        expect(page.layout_partial_name).to eq("standard_page")
      end
    end

    describe "#published_at" do
      context "with published_at date set" do
        let(:published_at) { 3.days.ago }
        let(:page) { build_stubbed(:alchemy_page, published_at: published_at) }

        it "returns the published_at value from database" do
          expect(page.published_at).to be_within(1.second).of(published_at)
        end
      end

      context "with published_at is nil" do
        let(:updated_at) { 3.days.ago }
        let(:page) { build_stubbed(:alchemy_page, published_at: nil, updated_at: updated_at) }

        it { expect(page.published_at).to be_nil }
      end
    end

    describe "#richtext_ingredients_ids" do
      let!(:page) { create(:alchemy_page) }

      let!(:expanded_element) do
        create :alchemy_element, :with_ingredients,
          name: "article",
          page_version: page.draft_version,
          folded: false
      end

      let!(:folded_element) do
        create :alchemy_element, :with_ingredients,
          name: "article",
          page_version: page.draft_version,
          folded: true
      end

      subject(:richtext_ingredients_ids) { page.richtext_ingredients_ids }

      it "returns ingredient ids for all expanded elements that have tinymce enabled" do
        expanded_rtf_ingredients = expanded_element.ingredients.richtexts
        expect(richtext_ingredients_ids).to eq(expanded_rtf_ingredients.pluck(:id))
        folded_rtf_ingredient = folded_element.ingredients.richtexts.first
        expect(richtext_ingredients_ids).to_not include(folded_rtf_ingredient.id)
      end

      context "with nested elements" do
        let!(:nested_expanded_element) do
          create :alchemy_element, :with_ingredients,
            name: "article",
            page_version: page.draft_version,
            parent_element: expanded_element,
            folded: false
        end

        let!(:nested_folded_element) do
          create :alchemy_element, :with_ingredients,
            name: "article",
            page_version: page.draft_version,
            parent_element: folded_element,
            folded: true
        end

        it "returns ingredient ids for all expanded nested elements that have tinymce enabled" do
          expanded_rtf_ingredients = expanded_element.ingredients.richtexts
          nested_expanded_rtf_ingredients = nested_expanded_element.ingredients.richtexts
          rtf_ingredient_ids = expanded_rtf_ingredients.pluck(:id) + nested_expanded_rtf_ingredients.pluck(:id)
          expect(richtext_ingredients_ids.sort).to eq(rtf_ingredient_ids)

          nested_folded_rtf_ingredient = nested_folded_element.ingredients.richtexts.first

          expect(richtext_ingredients_ids).to_not include(nested_folded_rtf_ingredient.id)
        end
      end
    end

    describe "metadata setters", :silence_deprecations do
      let(:page) { create(:alchemy_page) }

      before do
        allow(page.draft_version).to receive(:title=)
        allow(page.draft_version).to receive(:meta_description=)
        allow(page.draft_version).to receive(:meta_keywords=)
      end

      describe "#title=" do
        it "sets title on draft version" do
          page.title = "New Title"
          expect(page.draft_version).to have_received(:title=).with("New Title")
        end
      end

      describe "#meta_description=" do
        it "sets meta_descriptionon draft version" do
          page.meta_description = "New Description"
          expect(page.draft_version).to have_received(:meta_description=).with("New Description")
        end
      end

      describe "#meta_keywords=" do
        it "sets meta_keywords on draft version" do
          page.meta_keywords = "draft, keywords"
          expect(page.draft_version).to have_received(:meta_keywords=).with("draft, keywords")
        end
      end
    end

    describe "metadata getters" do
      context "with fixed attributes" do
        let(:page) { create(:alchemy_page, page_layout: "readonly") }

        describe "#title" do
          it "returns fixed value instead of version value" do
            expect(page.title).to eq(false)
          end
        end

        describe "#meta_description" do
          it "returns fixed value instead of version value" do
            expect(page.meta_description).to be_nil
          end
        end

        describe "#meta_keywords" do
          it "returns fixed value instead of version value" do
            expect(page.meta_keywords).to be_nil
          end
        end
      end

      context "with public version" do
        let(:page) { create(:alchemy_page, :public) }

        before do
          page.public_version.update!(
            title: "Public Title",
            meta_description: "Public Description",
            meta_keywords: "public, keywords"
          )
        end

        describe "#title" do
          it "returns the public version value" do
            expect(page.title).to eq("Public Title")
          end
        end

        describe "#meta_description" do
          it "returns fixed value instead of version value" do
            expect(page.meta_description).to eq("Public Description")
          end
        end

        describe "#meta_keywords" do
          it "returns fixed value instead of version value" do
            expect(page.meta_keywords).to eq("public, keywords")
          end
        end
      end

      context "with only draft version" do
        let(:page) { create(:alchemy_page) }

        before do
          page.draft_version.update!(
            title: "Draft Title",
            meta_description: "Draft Description",
            meta_keywords: "draft, keywords"
          )
        end

        describe "#title" do
          it "returns the draft version value" do
            expect(page.title).to eq("Draft Title")
          end
        end

        describe "#meta_description" do
          it "returns the draft version value" do
            expect(page.meta_description).to eq("Draft Description")
          end
        end

        describe "#meta_keywords" do
          it "returns the draft version value" do
            expect(page.meta_keywords).to eq("draft, keywords")
          end
        end
      end
    end

    describe "#fixed_attributes" do
      let(:page) { Alchemy::Page.new }

      it "holds an instance of FixedAttributes" do
        expect(page.fixed_attributes).to be_a(Alchemy::Page::FixedAttributes)
      end
    end

    describe "#attribute_fixed?" do
      let(:page) { Alchemy::Page.new }

      it "delegates to instance of FixedAttributes" do
        expect_any_instance_of(Alchemy::Page::FixedAttributes).to receive(:fixed?).with("yolo")
        page.attribute_fixed?("yolo")
      end
    end

    describe "#set_fixed_attributes" do
      context "when fixed attributes are defined" do
        let(:page) { create(:alchemy_page, page_layout: "readonly") }

        it "sets them before each save" do
          expect {
            page.update(name: "Foo")
          }.to_not change { page.name }
        end
      end
    end

    describe "#nodes" do
      let(:page) { create(:alchemy_page) }
      let(:parent) { create(:alchemy_node) }
      let(:node) { create(:alchemy_node, page: page, parent: parent) }

      it "returns all nodes the page is attached to" do
        expect(page.nodes).to include(node)
      end

      describe "after page updates" do
        subject { page.update(name: "foo") }

        before do
          node.update_columns(updated_at: 1.hour.ago)
          parent.update_columns(updated_at: 1.hour.ago)
        end

        it "touches all nodes and all their ancestors" do
          expect { subject }.to change { node.reload.updated_at }.and change { parent.reload.updated_at }
        end
      end
    end

    describe "#menus" do
      let(:page) { create(:alchemy_page) }
      let(:root_node) { create(:alchemy_node) }

      let!(:child_node) do
        create(:alchemy_node, page: page, parent: root_node)
      end

      it "returns all root nodes the page is attached to" do
        expect(page.menus).to include(root_node)
      end
    end
  end
end
