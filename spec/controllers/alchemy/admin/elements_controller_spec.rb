# frozen_string_literal: true

require "rails_helper"

module Alchemy
  describe Admin::ElementsController do
    routes { Alchemy::Engine.routes }

    let(:page_version) { create(:alchemy_page_version) }
    let(:element) { create(:alchemy_element, page_version: page_version) }
    let(:element_in_clipboard) { create(:alchemy_element, page_version: page_version) }
    let(:clipboard) { session[:alchemy_clipboard] = {} }

    context "as unauthorized user" do
      describe "#index" do
        it "redirects to login page" do
          get :index, params: {page_version_id: page_version.id}
          expect(response).to redirect_to("/login")
        end
      end

      describe "#new" do
        it "redirects to login page" do
          get :new, params: {page_version_id: page_version.id}
          expect(response).to redirect_to("/login")
        end
      end

      describe "#create" do
        it "redirects to login page" do
          post :create, params: {element: {name: "news", page_version_id: page_version.id}}
          expect(response).to redirect_to("/login")
        end
      end

      describe "#update" do
        it "redirects to login page" do
          put :update, params: {id: element.id, element: {tag_list: "Tag 1"}}
          expect(response).to redirect_to("/login")
        end
      end

      describe "#destroy" do
        it "redirects to login page" do
          delete :destroy, params: {id: element.id}
          expect(response).to redirect_to("/login")
        end
      end

      describe "#publish" do
        it "redirects to login page" do
          post :publish, params: {id: element.id}
          expect(response).to redirect_to("/login")
        end
      end

      describe "#order" do
        it "redirects to login page" do
          post :order, params: {element_id: element.id}
          expect(response).to redirect_to("/login")
        end
      end

      describe "#collapse" do
        it "redirects to login page" do
          post :collapse, params: {id: element.id}
          expect(response).to redirect_to("/login")
        end
      end

      describe "#collapse" do
        it "redirects to login page" do
          post :expand, params: {id: element.id}
          expect(response).to redirect_to("/login")
        end
      end
    end

    context "as author user" do
      before { authorize_user(:as_author) }

      describe "#index" do
        let!(:page_version) { create(:alchemy_page_version) }
        let!(:element) { create(:alchemy_element, page_version: page_version) }
        let!(:parent_for_nested) { create(:alchemy_element, :with_nestable_elements, page_version: page_version) }
        let!(:nested_element) { create(:alchemy_element, name: "slide", parent_element: parent_for_nested) }
        let!(:hidden_element) { create(:alchemy_element, page_version: page_version, public: false) }

        context "with fixed elements" do
          let!(:fixed_element) do
            create(:alchemy_element, :fixed, page_version: page_version)
          end

          let!(:fixed_hidden_element) do
            create(:alchemy_element, :fixed, public: false, page_version: page_version)
          end

          it "assigns fixed elements" do
            get :index, params: {page_version_id: page_version.id}
            expect(assigns(:fixed_elements)).to eq([fixed_element, fixed_hidden_element])
          end
        end

        it "assigns elements" do
          get :index, params: {page_version_id: page_version.id}
          expect(assigns(:elements)).to eq([element, parent_for_nested, hidden_element])
        end

        context "with alchemy_preview_time param" do
          it "sets Current.preview_time" do
            preview_time = "2025-06-15T12:00:00Z"
            expect(Alchemy::Current).to receive(:preview_time=).with(Time.zone.parse(preview_time))
            get :index, params: {page_version_id: page_version.id, alchemy_preview_time: preview_time}
          end
        end

        context "without alchemy_preview_time param" do
          it "does not set Current.preview_time" do
            expect(Alchemy::Current).not_to receive(:preview_time=)
            get :index, params: {page_version_id: page_version.id}
          end
        end
      end

      describe "#order" do
        let!(:element_1) { create(:alchemy_element) }
        let!(:element_2) { create(:alchemy_element, page_version: page_version) }
        let!(:element_3) { create(:alchemy_element, page_version: page_version) }
        let(:page_version) { element_1.page_version }

        it "sets new position for given element" do
          post :order, params: {element_id: element_3, position: 2}
          expect(Element.all.pluck(:id, :position)).to match_array([
            [element_1.id, 1],
            [element_3.id, 2],
            [element_2.id, 3]
          ])
        end

        it "saves position without validation" do
          # Create an element that would fail validation if validated
          element = create(:alchemy_element, page_version: page_version)

          # Stub validation to fail
          allow_any_instance_of(Element).to receive(:valid?).and_return(false)

          # Position should still be saved
          expect {
            post :order, params: {element_id: element.id, position: 2}
          }.to change { element.reload.position }.to(2)
        end

        context "when nested inside parent element" do
          let(:parent) { create(:alchemy_element, page_version: page_version) }

          it "touches the cache key of parent element" do
            parent.update_column(:updated_at, 3.days.ago)
            expect {
              post :order, params: {
                element_id: element_3.id,
                parent_element_id: parent.id
              }
            }.to change { parent.reload.updated_at }
          end

          it "assigns parent element id to each element" do
            post :order, params: {
              element_id: element_3,
              parent_element_id: parent.id
            }
            expect(element_3.reload.parent_element_id).to eq parent.id
          end

          context "and dragged outside of parent element" do
            before do
              element_3.update(parent_element: parent)
            end

            it "nils parent_element_id" do
              expect {
                post :order, params: {
                  element_id: element_3.id
                }
              }.to change { element_3.reload.parent_element_id }.to(nil)
            end
          end
        end
      end

      describe "#new" do
        let(:page_version) { create(:alchemy_page_version) }

        it "assign variable for all available element definitions" do
          expect_any_instance_of(Alchemy::Page).to receive(:available_element_definitions).twice { [] }
          get :new, params: {page_version_id: page_version.id}
        end

        context "with elements in clipboard" do
          let(:element) { create(:alchemy_element, page_version: page_version) }
          let(:clipboard_items) { [{"id" => element.id.to_s, "action" => "copy"}] }

          before { clipboard["elements"] = clipboard_items }

          it "should load all elements from clipboard" do
            expect(Element).to receive(:all_from_clipboard_for_page).and_return(clipboard_items)
            get :new, params: {page_version_id: page_version.id}
            expect(assigns(:clipboard_items)).to eq(clipboard_items)
          end
        end
      end

      describe "#create" do
        describe "insertion position" do
          before { element }

          it "should insert the element at bottom of list" do
            post :create, params: {element: {name: "news", page_version_id: page_version.id}}, xhr: true
            expect(page_version.elements.count).to eq(2)
            expect(page_version.elements.order(:position).last.name).to eq("news")
          end

          context "on a page with a setting for insert_elements_at of top" do
            before do
              expect(PageDefinition).to receive(:get).at_least(:once) do
                PageDefinition.new(
                  name: "news",
                  elements: ["news"],
                  insert_elements_at: "top"
                )
              end
            end

            it "should insert the element at top of list" do
              post :create, params: {element: {name: "news", page_version_id: page_version.id}}, xhr: true
              expect(page_version.elements.count).to eq(2)
              expect(page_version.elements.order(:position).first.name).to eq("news")
            end
          end
        end

        context "with parent_element_id given" do
          let(:parent_element) do
            create(:alchemy_element, :with_nestable_elements, page_version: page_version)
          end

          it "creates the element in the parent element" do
            post :create, params: {element: {name: "slide", page_version_id: page_version.id, parent_element_id: parent_element.id}}, xhr: true
            expect(Alchemy::Element.last.parent_element_id).to eq(parent_element.id)
          end
        end

        context "pasting from clipboard" do
          render_views

          before do
            clipboard["elements"] = [{"id" => element_in_clipboard.id.to_s, "action" => "cut"}]
          end

          it "should create an element from clipboard" do
            post :create, params: {paste_from_clipboard: element_in_clipboard.id, element: {page_version_id: page_version.id}}, xhr: true
            expect(response.status).to eq(201)
            expect(response.body).to match(/Successfully added new element/)
          end

          context "and with cut as action parameter" do
            it "should also remove the element id from clipboard" do
              post :create, params: {paste_from_clipboard: element_in_clipboard.id, element: {page_version_id: page_version.id}}, xhr: true
              expect(session[:alchemy_clipboard]["elements"].detect { |item| item["id"] == element_in_clipboard.id.to_s }).to be_nil
            end
          end

          context "with parent_element_id given" do
            let(:original_parent) { create(:alchemy_element, :with_nestable_elements, page_version: page_version) }
            let(:element_in_clipboard) { create(:alchemy_element, name: "slide", parent_element: original_parent) }
            let(:new_parent) { create(:alchemy_element, :with_nestable_elements, page_version: page_version) }

            it "moves the element to new parent" do
              post :create, params: {paste_from_clipboard: element_in_clipboard.id, element: {page_version_id: page_version.id, parent_element_id: new_parent.id}}, xhr: true
              expect(Alchemy::Element.last.parent_element_id).to eq(new_parent.id)
            end
          end
        end

        context "if element could not be saved" do
          subject { post :create, params: {element: {page_version_id: page_version.id}} }

          before do
            expect_any_instance_of(Element).to receive(:save).and_return false
          end

          it "renders the new template" do
            expect(subject).to render_template(:new)
          end
        end

        context "if an invalid nested element could not be saved" do
          let!(:parent) do
            create(:alchemy_element, :with_nestable_elements, page_version: page_version)
          end

          subject do
            post :create, params: {element: {name: "", page_version_id: page_version.id, parent_element_id: parent.id}}
          end

          it "assigns the parent element" do
            subject
            expect(assigns(:parent_element)).to eq(parent)
          end

          it "assigns only the elements nestable within the parent" do
            subject
            expect(assigns(:elements).map(&:name)).to match_array(parent.definition.nestable_elements)
          end
        end

        context "with ingredient validations" do
          subject do
            post :create, params: {element: {page_version_id: page_version.id, name: "all_you_can_eat"}}, xhr: true
          end

          it "creates element without error" do
            expect(subject).to render_template(:create)
          end
        end
      end

      describe "#update" do
        before do
          expect(Element).to receive(:find).at_least(:once).and_return(element)
        end

        context "with element having ingredients" do
          subject do
            put :update, params: {id: element.id, element: element_params}, format: :turbo_stream
          end

          let(:element) { create(:alchemy_element, :with_ingredients) }
          let(:ingredient) { element.ingredient_by_role(:headline) }
          let(:ingredients_attributes) { {0 => {id: ingredient.id, value: "Title"}} }
          let(:element_params) { {tag_list: "Tag 1", public: false, ingredients_attributes: ingredients_attributes} }

          it "updates all ingredients in element" do
            expect { subject }.to change { ingredient.value }.to("Title")
          end

          it "updates the element" do
            expect { subject }.to change { element.tag_list }.to(["Tag 1"])
          end

          context "failed validations" do
            it "displays validation failed notice" do
              expect(element).to receive(:update).and_return(false)
              subject
              expect(assigns(:element_validated)).to be_falsey
            end
          end
        end
      end

      describe "#destroy" do
        subject { delete :destroy, params: {id: element.id}, xhr: true }

        let!(:element) { create(:alchemy_element) }

        it "deletes the element" do
          expect { subject }.to change(Alchemy::Element, :count).to(0)
        end
      end

      describe "#collapse" do
        subject { post :collapse, params: {id: element.id} }

        let(:page) { create(:alchemy_page) }
        let(:element) { create(:alchemy_element, folded: false) }

        before do
          element.touchable_pages << page
        end

        it "sets folded to true." do
          expect(page).not_to receive(:touch)
          expect { subject }.to change { element.reload.folded }.to(true)
        end

        context "if element has nested elements" do
          let!(:nested_element) { create(:alchemy_element, parent_element: element) }
          let!(:nested_nested_element) { create(:alchemy_element, parent_element: nested_element) }
          let!(:nested_folded_element) { create(:alchemy_element, folded: true, parent_element: element) }
          let!(:nested_nested_folded_element) { create(:alchemy_element, folded: true, parent_element: nested_folded_element) }
          let!(:nested_compact_element) { create(:alchemy_element, :compact, parent_element: element) }
          let!(:nested_nested_compact_element) { create(:alchemy_element, :compact, parent_element: nested_compact_element) }

          it "collapses all nested not compact elements" do
            subject
            aggregate_failures do
              expect(nested_element.reload).to be_folded
              expect(nested_nested_element.reload).to be_folded
              expect(nested_folded_element.reload).to be_folded
              expect(nested_nested_folded_element.reload).to be_folded
              expect(nested_compact_element.reload).to_not be_folded
              expect(nested_nested_compact_element.reload).to_not be_folded
            end
          end

          it "returns json" do
            subject
            expect(JSON.parse(response.body)).to eq({
              "nestedElementIds" => [
                nested_element.id,
                nested_nested_element.id
              ],
              "title" => "Show content of this element."
            })
          end

          it "uses bounded queries regardless of nesting depth" do
            query_count = 0
            counter = ->(*, _) { query_count += 1 }

            ActiveSupport::Notifications.subscribed(counter, "sql.active_record") do
              subject
            end

            # Should use a small bounded number of queries (includes auth, session, etc.):
            # Key point: query count doesn't grow with nesting depth
            expect(query_count).to be <= 10
          end
        end
      end

      describe "#expand" do
        subject { post :expand, params: {id: element.id} }

        let(:page) { create(:alchemy_page) }
        let(:element) { create(:alchemy_element, folded: true) }

        before do
          element.touchable_pages << page
        end

        it "sets folded to false." do
          expect(page).not_to receive(:touch)
          expect { subject }.to change { element.reload.folded }.to(false)
        end

        context "if element has parent elements" do
          let!(:nested_element) { create(:alchemy_element, parent_element: element) }
          let!(:nested_nested_element) { create(:alchemy_element, folded: true, parent_element: nested_element) }
          let!(:nested_folded_element) { create(:alchemy_element, folded: true, parent_element: nested_nested_element) }
          let!(:nested_nested_folded_element) { create(:alchemy_element, folded: true, parent_element: nested_folded_element) }

          subject { post :expand, params: {id: nested_nested_folded_element.id} }

          it "expands all folded parent elements" do
            subject
            aggregate_failures do
              expect(nested_element.reload).to_not be_folded
              expect(nested_nested_element.reload).to_not be_folded
              expect(nested_folded_element.reload).to_not be_folded
              expect(nested_nested_folded_element.reload).to_not be_folded
            end
          end

          it "returns json with only the folded parent element ids" do
            subject
            expect(JSON.parse(response.body)).to eq({
              "parentElementIds" => [
                element.id,
                nested_nested_element.id,
                nested_folded_element.id
              ],
              "title" => "Hide this elements content."
            })
          end
        end
      end
    end

    context "as author on a page the author may not edit" do
      let(:locked_page_version) { create(:alchemy_page_version) }
      let!(:locked_element) { create(:alchemy_element, page_version: locked_page_version, folded: false) }

      before do
        authorize_user(:as_author)
        allow_any_instance_of(Page).to receive(:editable_by?) do |page, _user|
          page.id != locked_page_version.page_id
        end
      end

      describe "#new" do
        it "is not authorized" do
          get :new, params: {page_version_id: locked_page_version.id}
          expect(response).to redirect_to(admin_dashboard_path)
        end
      end

      describe "#create" do
        it "does not create an element" do
          expect {
            post :create, params: {element: {name: "news", page_version_id: locked_page_version.id}}, xhr: true
          }.not_to change(Element, :count)
        end

        context "pasting an element of that page from the clipboard" do
          before do
            clipboard["elements"] = [{"id" => locked_element.id.to_s, "action" => "copy"}]
          end

          it "does not copy the element" do
            expect {
              post :create, params: {paste_from_clipboard: locked_element.id, element: {page_version_id: page_version.id}}, xhr: true
            }.not_to change(Element, :count)
          end
        end
      end

      describe "#update" do
        it "does not update the element" do
          expect {
            put :update, params: {id: locked_element.id, element: {tag_list: "Tag 1"}}, xhr: true
          }.not_to change { locked_element.reload.tag_list }
        end
      end

      describe "#destroy" do
        it "does not delete the element" do
          expect {
            delete :destroy, params: {id: locked_element.id}, xhr: true
          }.not_to change(Element, :count)
        end
      end

      describe "#publish" do
        it "does not change the public state of the element" do
          expect {
            post :publish, params: {id: locked_element.id}
          }.not_to change { locked_element.reload.public }
        end
      end

      describe "#order" do
        let!(:other_element) { create(:alchemy_element, page_version: locked_page_version) }

        it "does not change the position of the element" do
          expect {
            post :order, params: {element_id: other_element.id, position: 1}
          }.not_to change { other_element.reload.position }
        end

        context "moving an element into a parent element of that page" do
          let!(:locked_parent) { create(:alchemy_element, :with_nestable_elements, page_version: locked_page_version) }
          let!(:own_element) { create(:alchemy_element, name: "slide", page_version: page_version) }

          it "does not move the element" do
            expect {
              post :order, params: {element_id: own_element.id, parent_element_id: locked_parent.id, position: 1}
            }.not_to change { own_element.reload.parent_element_id }
          end
        end
      end

      describe "#collapse" do
        it "does not fold the element" do
          expect {
            post :collapse, params: {id: locked_element.id}
          }.not_to change { locked_element.reload.folded }
        end
      end

      describe "#expand" do
        before { locked_element.update_columns(folded: true) }

        it "does not unfold the element" do
          expect {
            post :expand, params: {id: locked_element.id}
          }.not_to change { locked_element.reload.folded }
        end
      end
    end
  end
end
