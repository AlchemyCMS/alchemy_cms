# frozen_string_literal: true

require "rails_helper"

module Alchemy
  describe "alchemy/pages/_meta_data" do
    let!(:language) { create(:alchemy_language, code: :en) }
    let(:root_page) { Page.new }
    let(:page) do
      build(:alchemy_page, language_code: "en", urlname: "roadrunner").tap do |p|
        p.draft_version&.title = "Road Runner"
      end
    end
    let(:title_prefix) { "" }
    let(:title_suffix) { "" }
    let(:title_separator) { "" }

    subject do
      render "alchemy/pages/meta_data", title_prefix: title_prefix, title_suffix: title_suffix, title_separator: title_separator
    end

    context "when current page is set" do
      before { view.instance_variable_set(:@page, page) }

      describe "meta keywords" do
        context "are set" do
          before { allow(page).to receive_messages(meta_keywords: "cartoon, road runner") }

          it "renders the keywords in the correct meta tag" do
            is_expected.to match(/meta name="keywords" content="cartoon, road runner" lang="en"/)
          end
        end

        context "are not set" do
          before { allow(Language).to receive(:current_root_page).and_return(root_page) }

          context "but the language root page has meta keywords" do
            before { allow(root_page).to receive(:meta_keywords).and_return("keywords, language, root") }

            it "renders its keywords in the correct meta tag" do
              is_expected.to match(/meta name="keywords" content="keywords, language, root" lang="en"/)
            end
          end

          context "and the language root page is also missing meta keywords" do
            it "does not render the meta keywords tag" do
              is_expected.not_to match(/meta name="keywords"/)
            end
          end
        end
      end

      describe "meta description" do
        context "is set" do
          before { allow(page).to receive_messages(meta_description: "road runner goes meep meep") }

          it "renders the description in the correct meta tag" do
            is_expected.to match(/meta name="description" content="road runner goes meep meep"/)
          end
        end

        context "is not set" do
          before { allow(Language).to receive(:current_root_page).and_return(root_page) }

          context "but the language root page has a meta description" do
            before { allow(root_page).to receive(:meta_description).and_return("description from language root") }

            it "renders its description in the correct meta tag" do
              is_expected.to match(/meta name="description" content="description from language root"/)
            end
          end

          context "and the language root page is also missing a meta description" do
            it "does not render the meta description tag" do
              is_expected.not_to match(/meta name="description"/)
            end
          end
        end
      end

      describe "title" do
        it "renders the title tag for the current page" do
          is_expected.to match(/<title>Road Runner<\/title>/)
        end

        context "with a given prefix and separator" do
          let(:title_prefix) { "C64" }
          let(:title_separator) { " - " }

          it "renders the prefixed title" do
            is_expected.to match(/<title>C64 - Road Runner<\/title>/)
          end
        end

        context "with a given suffix and separator" do
          let(:title_suffix) { "C64" }
          let(:title_separator) { " - " }

          it "renders the suffixed title" do
            is_expected.to match(/<title>Road Runner - C64<\/title>/)
          end
        end

        context "with a given prefix, suffix and separator" do
          let(:title_prefix) { "C64" }
          let(:title_suffix) { "Platform game" }
          let(:title_separator) { " - " }

          it "renders the suffixed title" do
            is_expected.to match(/<title>C64 - Road Runner - Platform game<\/title>/)
          end
        end

        context "with a title containing HTML" do
          before { page.draft_version.title = "</title><script>alert(1)</script><title>" }

          it "renders the escaped title" do
            is_expected.to include("<title>&lt;/title&gt;&lt;script&gt;alert(1)&lt;/script&gt;&lt;title&gt;</title>")
            is_expected.not_to include("<script>")
          end
        end
      end

      describe "meta robots" do
        context "when robots may index" do
          it "renders 'index'" do
            is_expected.to match(/meta name="robots" content="index/)
          end

          context "and robots may follow the links" do
            it "renders 'follow'" do
              is_expected.to match(/meta name="robots" content="index, follow"/)
            end
          end

          context "and robots are not allowed to follow links" do
            before { allow(page).to receive_messages(robot_follow?: false) }

            it "renders 'nofollow'" do
              is_expected.to match(/meta name="robots" content="index, nofollow"/)
            end
          end
        end

        context "when robots are not allowed to index" do
          before { allow(page).to receive_messages(robot_index?: false) }

          it "renders 'noindex'" do
            is_expected.to match(/meta name="robots" content="noindex/)
          end

          context "and robots may follow the links" do
            it "renders 'follow'" do
              is_expected.to match(/meta name="robots" content="noindex, follow"/)
            end
          end
          context "and robots are not allowed to follow links" do
            before { allow(page).to receive_messages(robot_follow?: false) }

            it "renders 'nofollow'" do
              is_expected.to match(/meta name="robots" content="noindex, nofollow"/)
            end
          end
        end
      end
    end

    context "when current page is not set" do
      it "renders nothing" do
        is_expected.to eq ""
      end
    end
  end
end
