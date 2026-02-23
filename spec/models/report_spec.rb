require 'rails_helper'

RSpec.describe Report, type: :model do
  describe 'associations' do
    it { is_expected.to belong_to(:reporter).class_name('User') }
    it { is_expected.to belong_to(:reportable) }
    it { is_expected.to belong_to(:resolved_by).class_name('User').optional }
  end

  describe 'validations' do
    subject { build(:report) }

    it { is_expected.to validate_inclusion_of(:reason).in_array(Report::REASONS) }
    it { is_expected.to validate_inclusion_of(:status).in_array(Report::STATUSES) }
    it 'enforces uniqueness of reporter per reportable' do
      report = create(:report)
      duplicate = build(:report, reporter: report.reporter, reportable: report.reportable)
      expect(duplicate).not_to be_valid
    end
  end

  describe 'scopes' do
    let!(:pending_report) { create(:report, status: 'pending') }
    let!(:resolved_report) { create(:report, status: 'resolved') }
    let!(:dismissed_report) { create(:report, status: 'dismissed') }

    it '.pending returns only pending reports' do
      expect(Report.pending).to eq([pending_report])
    end

    it '.resolved returns only resolved reports' do
      expect(Report.resolved).to eq([resolved_report])
    end

    it '.dismissed returns only dismissed reports' do
      expect(Report.dismissed).to eq([dismissed_report])
    end
  end
end
