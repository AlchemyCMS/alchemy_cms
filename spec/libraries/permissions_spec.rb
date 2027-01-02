# frozen_string_literal: true

require "rails_helper"
require "cancan/matchers"

describe Alchemy::Permissions do
  subject { ability }

  let(:ability) { Alchemy::Permissions.new(user) }
  let(:attachment) { mock_model(Alchemy::Attachment, restricted?: false) }
  let(:restricted_attachment) { mock_model(Alchemy::Attachment, restricted?: true) }
  let(:picture) { mock_model(Alchemy::Picture, restricted?: false) }
  let(:restricted_picture) { mock_model(Alchemy::Picture, restricted?: true) }
  let(:public_page) { build(:alchemy_page, :public, restricted: false) }
  let(:unpublic_page) { build(:alchemy_page) }
  let(:restricted_page) { build(:alchemy_page, :public, restricted: true) }
  let(:role_restricted_page) do
    build(:alchemy_page, :public, restricted: true, permitted_roles: %w[restricted_test])
  end
  let(:roleless_restricted_page) do
    build(:alchemy_page, :public, restricted: true, permitted_roles: [])
  end
  let(:public_version) { build(:alchemy_page_version, :published) }
  let(:draft_version) { build(:alchemy_page_version) }
  let(:site) { create(:alchemy_site, :public) }
  let(:other_site) { create(:alchemy_site, :public, host: "other.example.com") }
  let(:element_language) { build(:alchemy_language, public: true, site: site) }
  let(:other_site_language) { build(:alchemy_language, public: true, site: other_site) }
  let(:non_public_language) { build(:alchemy_language, :german, public: false, site: site) }
  let(:published_element) do
    mock_model(Alchemy::Element, restricted?: false, public?: true, page_version: public_version, language: element_language)
  end
  let(:restricted_element) do
    mock_model(Alchemy::Element, restricted?: true, public?: true, page_version: public_version, language: element_language)
  end
  let(:draft_element) do
    mock_model(Alchemy::Element, restricted?: false, public?: true, page_version: draft_version, language: element_language)
  end
  let(:other_site_element) do
    mock_model(Alchemy::Element, restricted?: false, public?: true, page_version: public_version, language: other_site_language)
  end
  let(:non_public_language_element) do
    mock_model(Alchemy::Element, restricted?: false, public?: true, page_version: public_version, language: non_public_language)
  end
  let(:language) { build(:alchemy_language) }
  let(:public_node) { build(:alchemy_node, name: nil, page: public_page) }
  let(:external_node) { build(:alchemy_node, :with_url) }
  let(:restricted_node) { build(:alchemy_node, name: nil, page: restricted_page) }
  let(:role_restricted_node) { build(:alchemy_node, name: nil, page: role_restricted_page) }
  let(:unpublished_node) { build(:alchemy_node, name: nil, page: unpublic_page) }

  context "A guest user" do
    let(:user) { nil }

    before { Alchemy::Current.site = site }

    it "can only download not restricted attachments" do
      is_expected.to be_able_to(:download, attachment)
      is_expected.not_to be_able_to(:download, restricted_attachment)
    end

    it "can only see not restricted attachments" do
      is_expected.to be_able_to(:show, attachment)
      is_expected.not_to be_able_to(:show, restricted_attachment)
    end

    it "can only visit not restricted pages" do
      is_expected.to be_able_to(:show, public_page)
      is_expected.not_to be_able_to(:show, restricted_page)
      is_expected.to be_able_to(:index, public_page)
      is_expected.not_to be_able_to(:index, restricted_page)
    end

    it "can only see public not restricted elements" do
      is_expected.to be_able_to(:show, published_element)
      is_expected.not_to be_able_to(:show, restricted_element)
      is_expected.to be_able_to(:index, published_element)
      is_expected.not_to be_able_to(:index, restricted_element)
    end

    it "can not see elements of an unpublished page version" do
      is_expected.not_to be_able_to(:show, draft_element)
      is_expected.not_to be_able_to(:index, draft_element)
    end

    it "can not see elements from another site or a non-public language" do
      is_expected.not_to be_able_to(:show, other_site_element)
      is_expected.not_to be_able_to(:index, other_site_element)
      is_expected.not_to be_able_to(:show, non_public_language_element)
      is_expected.not_to be_able_to(:index, non_public_language_element)
    end

    it "can only see nodes linking to public not restricted pages or external urls" do
      is_expected.to be_able_to(:read, public_node)
      is_expected.to be_able_to(:read, external_node)
      is_expected.not_to be_able_to(:read, restricted_node)
      is_expected.not_to be_able_to(:read, unpublished_node)
    end
  end

  context "A member" do
    let(:user) { build(:alchemy_dummy_user, :as_member) }

    before { Alchemy::Current.site = site }

    it "can download all attachments" do
      is_expected.to be_able_to(:download, attachment)
      is_expected.to be_able_to(:download, restricted_attachment)
    end

    it "can not update page versions" do
      is_expected.to_not be_able_to(:update, create(:alchemy_page).draft_version)
    end

    it "can see all attachments" do
      is_expected.to be_able_to(:show, attachment)
      is_expected.to be_able_to(:show, restricted_attachment)
    end

    it "can visit restricted pages" do
      is_expected.to be_able_to(:show, public_page)
      is_expected.to be_able_to(:show, restricted_page)
      is_expected.to be_able_to(:index, public_page)
      is_expected.to be_able_to(:index, restricted_page)
    end

    it "can see public restricted elements" do
      is_expected.to be_able_to(:show, published_element)
      is_expected.to be_able_to(:show, restricted_element)
      is_expected.to be_able_to(:index, published_element)
      is_expected.to be_able_to(:index, restricted_element)
    end

    it "can not see elements of an unpublished page version" do
      is_expected.not_to be_able_to(:show, draft_element)
      is_expected.not_to be_able_to(:index, draft_element)
    end

    it "can not see elements from another site or a non-public language" do
      is_expected.not_to be_able_to(:show, other_site_element)
      is_expected.not_to be_able_to(:index, other_site_element)
      is_expected.not_to be_able_to(:show, non_public_language_element)
      is_expected.not_to be_able_to(:index, non_public_language_element)
    end

    it "can see nodes linking to restricted pages readable with their role" do
      is_expected.to be_able_to(:read, public_node)
      is_expected.to be_able_to(:read, external_node)
      is_expected.to be_able_to(:read, restricted_node)
      is_expected.not_to be_able_to(:read, unpublished_node)
    end

    it "can not see nodes linking to pages restricted to a role they do not have" do
      is_expected.not_to be_able_to(:read, role_restricted_node)
    end

    it "can not visit pages restricted to a role they do not have" do
      is_expected.not_to be_able_to(:show, role_restricted_page)
      is_expected.not_to be_able_to(:index, role_restricted_page)
    end

    it "can not visit restricted pages without any role" do
      is_expected.not_to be_able_to(:show, roleless_restricted_page)
      is_expected.not_to be_able_to(:index, roleless_restricted_page)
    end

    it "can query accessible pages" do
      expect { Alchemy::Page.accessible_by(ability, :read).to_a }.to_not raise_error
    end
  end

  context "A member with an additional role" do
    let(:user) { build(:alchemy_dummy_user, alchemy_roles: %w[member restricted_test]) }

    it "can visit pages restricted to any of their roles" do
      is_expected.to be_able_to(:show, public_page)
      is_expected.to be_able_to(:show, restricted_page)
      is_expected.to be_able_to(:show, role_restricted_page)
    end

    it "can see nodes linking to pages restricted to any of their roles" do
      is_expected.to be_able_to(:read, restricted_node)
      is_expected.to be_able_to(:read, role_restricted_node)
    end

    it "can not visit restricted pages without any role" do
      is_expected.not_to be_able_to(:show, roleless_restricted_page)
    end
  end

  context "A user having only the additional role" do
    let(:user) { build(:alchemy_dummy_user, alchemy_roles: %w[restricted_test]) }

    # Restricted roles grant access within the member rules. They do not
    # promote a user to a member on their own.
    it "can not visit any restricted page" do
      is_expected.not_to be_able_to(:show, restricted_page)
      is_expected.not_to be_able_to(:show, role_restricted_page)
    end
  end

  context "An author" do
    let(:user) { build(:alchemy_dummy_user, :as_author) }

    it "can leave the admin area" do
      is_expected.to be_able_to(:leave, :alchemy_admin)
    end

    it "can visit the dashboard" do
      is_expected.to be_able_to(:index, :alchemy_admin_dashboard)
      is_expected.to be_able_to(:info, :alchemy_admin_dashboard)
    end

    it "can edit page content" do
      is_expected.to be_able_to(:show, unpublic_page)
      is_expected.to be_able_to(:index, Alchemy::Page)
      is_expected.to be_able_to(:info, Alchemy::Page)
      is_expected.to be_able_to(:configure, Alchemy::Page)
      is_expected.to be_able_to(:update, Alchemy::Page)
      is_expected.to be_able_to(:fold, Alchemy::Page)
      is_expected.to be_able_to(:link, Alchemy::Page)
      is_expected.to be_able_to(:visit, Alchemy::Page)
      is_expected.to be_able_to(:unlock, Alchemy::Page)
    end

    it "can not publish pages" do
      is_expected.to_not be_able_to(:publish, Alchemy::Page)
    end

    it "can manage elements" do
      is_expected.to be_able_to(:manage, Alchemy::Element)
    end

    it "can see all attachments" do
      is_expected.to be_able_to(:read, Alchemy::Attachment)
      is_expected.to be_able_to(:download, Alchemy::Attachment)
    end

    it "can see all pictures" do
      is_expected.to be_able_to(:read, Alchemy::Picture)
      is_expected.to be_able_to(:url, Alchemy::Picture)
    end

    it "can manage ingredients" do
      is_expected.to be_able_to(:manage, Alchemy::Ingredient)
    end

    it "can manage the clipboard" do
      is_expected.to be_able_to(:manage, :alchemy_admin_clipboard)
    end

    it "can see tags" do
      is_expected.to be_able_to(:read, Alchemy::Tag)
      is_expected.to be_able_to(:autocomplete, Alchemy::Tag)
    end

    it "can index layoutpages" do
      is_expected.to be_able_to(:index, :alchemy_admin_layoutpages)
    end

    describe "page versions" do
      let(:page) { create(:alchemy_page, :public) }

      it "can update the draft version" do
        is_expected.to be_able_to(:update, page.draft_version)
        is_expected.to be_able_to(:edit, page.draft_version)
      end

      it "can not update the public version" do
        is_expected.to_not be_able_to(:update, page.public_version)
      end

      context "of a page reserved for other roles" do
        before { allow_any_instance_of(Alchemy::Page).to receive(:editable_by?).and_return(false) }

        it "can not update the draft version" do
          is_expected.to_not be_able_to(:update, page.draft_version)
        end
      end
    end
  end

  context "An editor" do
    let(:user) { build(:alchemy_dummy_user, :as_editor) }

    it "can manage pages" do
      is_expected.to be_able_to(:copy, Alchemy::Page)
      is_expected.to be_able_to(:copy_language_tree, Alchemy::Page)
      is_expected.to be_able_to(:create, Alchemy::Page)
      is_expected.to be_able_to(:destroy, Alchemy::Page)
      is_expected.to be_able_to(:flush, Alchemy::Page)
      is_expected.to be_able_to(:order, Alchemy::Page)
      is_expected.to be_able_to(:switch_language, Alchemy::Page)
      is_expected.to be_able_to(:switch, Alchemy::Language)
    end

    context "with a page reserved for other roles" do
      let(:page) { build(:alchemy_page, page_layout: "reserved") }

      before do
        allow(Alchemy::PageDefinition).to receive(:all).and_wrap_original do |original|
          original.call + [Alchemy::PageDefinition.new(name: "reserved", editable_by: %w[freelancer admin])]
        end
      end

      it "can not copy the page" do
        is_expected.to_not be_able_to(:copy, page)
      end

      context "if the user also has one of the roles" do
        let(:user) { build(:alchemy_dummy_user, alchemy_roles: %w[editor freelancer]) }

        it "can copy the page" do
          is_expected.to be_able_to(:copy, page)
        end
      end

      context "if the user is an admin" do
        let(:user) { build(:alchemy_dummy_user, :as_admin) }

        it "can copy the page" do
          is_expected.to be_able_to(:copy, page)
        end
      end
    end

    it "can update layoutpages" do
      is_expected.to be_able_to(:update, :alchemy_admin_layoutpages)
    end

    context "if page language is public" do
      let(:language) { create(:alchemy_language, :german, public: true) }
      let(:page) { create(:alchemy_page, language: language) }

      it "can publish pages" do
        is_expected.to be_able_to(:publish, page)
      end
    end

    context "if page language is not public" do
      let(:language) { create(:alchemy_language, :german, public: false) }
      let(:page) { create(:alchemy_page, language: language) }

      it "cannot publish pages" do
        is_expected.to_not be_able_to(:publish, page)
      end
    end

    it "can manage attachments" do
      is_expected.to be_able_to(:manage, Alchemy::Attachment)
    end

    it "can manage pictures" do
      is_expected.to be_able_to(:manage, Alchemy::Picture)
    end

    it "can manage tags" do
      is_expected.to be_able_to(:manage, Alchemy::Tag)
    end
  end

  context "An admin" do
    let(:user) { build(:alchemy_dummy_user, :as_admin) }

    it "can check for alchemy updates" do
      is_expected.to be_able_to(:update_check, :alchemy_admin_dashboard)
    end

    it "can manage languages" do
      is_expected.to be_able_to(:manage, Alchemy::Language)
    end

    it "can manage sites" do
      is_expected.to be_able_to(:manage, Alchemy::Site)
    end

    it "can not update the public version of a page" do
      is_expected.to_not be_able_to(:update, create(:alchemy_page, :public).public_version)
    end
  end

  context "A logged in user without a role" do
    let(:user) { mock_model(Alchemy.config.user_class, alchemy_roles: []) }

    it "can only see public not restricted pages (like the guest role)" do
      is_expected.to be_able_to(:show, public_page)
      is_expected.not_to be_able_to(:show, restricted_page)
    end
  end
end
