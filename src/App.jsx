import { useCallback, useEffect, useMemo, useState } from 'react'
import AppLayout from './components/layout/AppLayout'
import ConfirmModal from './components/ui/ConfirmModal'
import LocalMigrationModal from './components/ui/LocalMigrationModal'
import Toast from './components/ui/Toast'
import useBudgets from './hooks/useBudgets'
import useCompanySettings from './hooks/useCompanySettings'
import useAuth from './hooks/useAuth'
import useMembership from './hooks/useMembership'
import AccessRestricted from './pages/AccessRestricted'
import EmployeeArea from './pages/EmployeeArea'
import Workers from './pages/Workers'
import WorkSessions from './pages/WorkSessions'
import WorkReports from './pages/WorkReports'
import Incidents from './pages/Incidents'
import { isSupabaseConfigured } from './lib/supabaseClient'
import Dashboard from './pages/Dashboard'
import ForgotPassword from './pages/ForgotPassword'
import Login from './pages/Login'
import NewBudget from './pages/NewBudget'
import Register from './pages/Register'
import Settings from './pages/Settings'
import Documents from './pages/Documents'
import MonthlyControl from './pages/MonthlyControl'
import LaborAlerts from './pages/LaborAlerts'
import Tenders from './pages/Tenders'
import Works from './pages/Works'
import OperationsDashboard from './pages/OperationsDashboard'
import ModuleHub from './pages/ModuleHub'
import SupabaseMissingConfig from './pages/SupabaseMissingConfig'
import {
  clearMigratedLocalBusinessData,
  getLocalMigrationSummary,
  migrateLocalDataToSupabase,
  omitLocalMigration,
} from './services/supabase/migrationService'
import { calculateBudgetTotals } from './utils/budgetCalculations'
import {
  createBudgetDirtySnapshot,
  hasUnsavedChanges,
} from './utils/budgetDirtyState'
import { getNextBudgetNumber } from './utils/budgetNumber'
import { COMPANY_NAME, LOGO_ISOTYPE } from './config/branding'
import { getErrorMessage, logTechnicalError } from './utils/errorMessages'

function App() {
  const [activePage, setActivePage] = useState('dashboard')
  const [authPage, setAuthPage] = useState('login')
  const [budgetSnapshot, setBudgetSnapshot] = useState(null)
  const [selectedBudget, setSelectedBudget] = useState(null)
  const [currentBudgetId, setCurrentBudgetId] = useState(null)
  const [formKey, setFormKey] = useState('new')
  const [lastSavedSnapshot, setLastSavedSnapshot] = useState(null)
  const [pendingNavigation, setPendingNavigation] = useState(null)
  const [localMigrationSummary, setLocalMigrationSummary] = useState(null)
  const [migrationStatus, setMigrationStatus] = useState('idle')
  const [pdfStatus, setPdfStatus] = useState('idle')
  const [pdfGeneratingId, setPdfGeneratingId] = useState(null)
  const [saveStatus, setSaveStatus] = useState('idle')
  const [toast, setToast] = useState(null)
  const { loading: authLoading, session, signOut, user } = useAuth()
  const membership = useMembership()
  const {
    refreshSettings,
    resetSettings,
    saveSettings,
    settings: companySettings,
  } = useCompanySettings(Boolean(session && membership.canManageBusiness))
  const {
    budgets,
    duplicateExistingBudget,
    editBudget,
    loading,
    removeBudget,
    refreshBudgets,
    saveNewBudget,
    updateBudgetStatus,
  } = useBudgets(Boolean(session && membership.canManageBusiness))

  const handleShowToast = useCallback((nextToast) => {
    setToast(nextToast)
    window.setTimeout(() => setToast(null), 2200)
  }, [])

  const isBudgetDirty = useMemo(
    () => hasUnsavedChanges(budgetSnapshot, lastSavedSnapshot),
    [budgetSnapshot, lastSavedSnapshot],
  )

  useEffect(() => {
    if (!isBudgetDirty) {
      return undefined
    }

    const handleBeforeUnload = (event) => {
      event.preventDefault()
      event.returnValue = ''
    }

    window.addEventListener('beforeunload', handleBeforeUnload)
    return () => window.removeEventListener('beforeunload', handleBeforeUnload)
  }, [isBudgetDirty])

  useEffect(() => {
    const timerId = window.setTimeout(() => {
      if (!user?.id) {
        setLocalMigrationSummary(null)
        return
      }

      const summary = getLocalMigrationSummary(user.id)
      setLocalMigrationSummary(summary.hasData ? summary : null)
    }, 0)

    return () => window.clearTimeout(timerId)
  }, [user?.id])

  const runOrConfirmNavigation = useCallback(
    (callback) => {
      if (activePage === 'new-budget' && isBudgetDirty) {
        setPendingNavigation(() => callback)
        return
      }

      callback()
    },
    [activePage, isBudgetDirty],
  )

  const handleNavigate = (page) => {
    if (page === 'new-budget') {
      runOrConfirmNavigation(handleCreateBudget)
      return
    }

    runOrConfirmNavigation(() => setActivePage(page))
  }

  const handleCreateBudget = () => {
    setSelectedBudget(null)
    setCurrentBudgetId(null)
    setFormKey(`new-${Date.now()}`)
    setBudgetSnapshot(null)
    setLastSavedSnapshot(null)
    setSaveStatus('idle')
    setActivePage('new-budget')
  }

  const handleOpenBudget = (budget) => {
    setSelectedBudget(budget)
    setCurrentBudgetId(budget.id)
    setFormKey(budget.id)
    const snapshotBudget = {
      ...budget,
      summary: {
        discountPercent: budget.discountPercentage,
        ivaPercent: budget.vatPercentage,
      },
    }
    setBudgetSnapshot(snapshotBudget)
    setLastSavedSnapshot(createBudgetDirtySnapshot(snapshotBudget))
    setSaveStatus('idle')
    setActivePage('new-budget')
  }

  const handleBudgetChange = useCallback((budget) => {
    setBudgetSnapshot(budget)
    setLastSavedSnapshot((currentSnapshot) =>
      currentSnapshot || createBudgetDirtySnapshot(budget),
    )
  }, [])

  const buildPdfTotals = (budget) => {
    const discountPercent = budget.summary?.discountPercent ?? budget.discountPercentage ?? '0'
    const ivaPercent = budget.summary?.ivaPercent ?? budget.vatPercentage ?? '21'

    return calculateBudgetTotals(budget.chapters || [], discountPercent, ivaPercent)
  }

  const handleGeneratePdf = async (budget = budgetSnapshot) => {
    if (!budget) {
      return
    }

    setPdfStatus('generating')
    setPdfGeneratingId(budget.id || 'current')

    try {
      const { generateBudgetPdf } = await import('./utils/generateBudgetPdf')
      await generateBudgetPdf(
        {
          ...budget,
          summary: {
            discountPercent:
              budget.summary?.discountPercent ?? budget.discountPercentage ?? '0',
            ivaPercent: budget.summary?.ivaPercent ?? budget.vatPercentage ?? '21',
          },
        },
        buildPdfTotals(budget),
        companySettings,
      )
      handleShowToast({ message: 'PDF generado', type: 'success' })
    } catch (error) {
      logTechnicalError(error, 'Error generando PDF rapido')
      handleShowToast({ message: getErrorMessage(error), type: 'error' })
    } finally {
      setPdfStatus('idle')
      setPdfGeneratingId(null)
    }
  }

  const handleGenerateProfessionalPdf = async (budget = budgetSnapshot) => {
    if (!budget) {
      return
    }

    setPdfStatus('generating')
    setPdfGeneratingId(budget.id || 'current')

    try {
      const { generateProfessionalBudgetPdf } = await import(
        './utils/generateProfessionalBudgetPdf'
      )
      await generateProfessionalBudgetPdf(
        {
          ...budget,
          summary: {
            discountPercent:
              budget.summary?.discountPercent ?? budget.discountPercentage ?? '0',
            ivaPercent: budget.summary?.ivaPercent ?? budget.vatPercentage ?? '21',
          },
        },
        buildPdfTotals(budget),
        companySettings,
      )
      handleShowToast({ message: 'PDF profesional generado', type: 'success' })
    } catch (error) {
      logTechnicalError(error, 'Error generando PDF profesional')
      handleShowToast({ message: getErrorMessage(error), type: 'error' })
    } finally {
      setPdfStatus('idle')
      setPdfGeneratingId(null)
    }
  }

  const handleSaveDraft = async () => {
    if (!budgetSnapshot || saveStatus === 'saving') {
      return
    }

    setSaveStatus('saving')

    try {
      const payload = {
        ...budgetSnapshot,
        id: currentBudgetId || budgetSnapshot.id,
        status: budgetSnapshot.status || 'draft',
      }
      const savedBudget = payload.id
        ? await editBudget(payload.id, payload)
        : await saveNewBudget(payload)

      setCurrentBudgetId(savedBudget.id)
      setSelectedBudget(savedBudget)
      setBudgetSnapshot({
        ...savedBudget,
        summary: {
          discountPercent: savedBudget.discountPercentage,
          ivaPercent: savedBudget.vatPercentage,
        },
      })
      setLastSavedSnapshot(
        createBudgetDirtySnapshot({
          ...savedBudget,
          summary: {
            discountPercent: savedBudget.discountPercentage,
            ivaPercent: savedBudget.vatPercentage,
          },
        }),
      )
      setSaveStatus('saved')
      handleShowToast({ message: 'Guardado', type: 'success' })
      window.setTimeout(() => setSaveStatus('idle'), 1600)
    } catch (error) {
      logTechnicalError(error, 'Error guardando presupuesto')
      setSaveStatus('error')
      handleShowToast({ message: getErrorMessage(error), type: 'error' })
      window.setTimeout(() => setSaveStatus('idle'), 2200)
    }
  }

  const handleDuplicateBudget = async (id) => {
    try {
      const duplicatedBudget = await duplicateExistingBudget(id)
      if (duplicatedBudget) {
        handleShowToast({ message: 'Presupuesto duplicado', type: 'success' })
      }
    } catch (error) {
      logTechnicalError(error, 'Error duplicando presupuesto')
      handleShowToast({ message: getErrorMessage(error), type: 'error' })
    }
  }

  const handleUpdateBudgetStatus = async (id, status) => {
    try {
      await updateBudgetStatus(id, status)
    } catch (error) {
      logTechnicalError(error, 'Error actualizando estado')
      handleShowToast({ message: getErrorMessage(error), type: 'error' })
    }
  }

  const handleSignOut = async () => {
    try {
      await signOut()
    } catch (error) {
      logTechnicalError(error, 'Error cerrando sesion')
      handleShowToast({ message: getErrorMessage(error), type: 'error' })
    }
  }

  const handleSaveSettings = async (nextSettings) => {
    if (nextSettings) {
      return saveSettings(nextSettings)
    }

    return resetSettings()
  }

  const handleBackFromBudget = () => {
    runOrConfirmNavigation(() => setActivePage('dashboard'))
  }

  const handleDataImported = async () => {
    await Promise.all([refreshBudgets(), refreshSettings()])
  }

  const handleImportLocalData = async () => {
    if (!user?.id) {
      return
    }

    setMigrationStatus('loading')
    try {
      const result = await migrateLocalDataToSupabase(user.id)
      await refreshBudgets()
      await refreshSettings()
      setMigrationStatus('completed')
      handleShowToast({
        message: `Migracion completada: ${result.importedBudgets} presupuestos importados`,
        type: 'success',
      })
    } catch (error) {
      logTechnicalError(error, 'Error migrando datos locales')
      setMigrationStatus('idle')
      handleShowToast({ message: getErrorMessage(error), type: 'error' })
    }
  }

  const handleOmitLocalMigration = () => {
    if (user?.id) {
      omitLocalMigration(user.id)
    }
    setLocalMigrationSummary(null)
    setMigrationStatus('idle')
  }

  const handleClearLocalCopy = () => {
    clearMigratedLocalBusinessData()
    setLocalMigrationSummary(null)
    setMigrationStatus('idle')
    handleShowToast({ message: 'Copia local eliminada', type: 'success' })
  }

  const handleDeleteBudget = async (id) => {
    try {
      await removeBudget(id)
      handleShowToast({ message: 'Presupuesto eliminado', type: 'success' })
    } catch (error) {
      logTechnicalError(error, 'Error eliminando presupuesto')
      handleShowToast({ message: getErrorMessage(error), type: 'error' })
    }
  }

  const handleConfirmNavigation = () => {
    const navigation = pendingNavigation
    setPendingNavigation(null)
    setLastSavedSnapshot(null)
    navigation?.()
  }

  if (!isSupabaseConfigured) {
    return <SupabaseMissingConfig />
  }

  if (authLoading) {
    return (
      <main className="flex min-h-svh flex-col items-center justify-center gap-3 bg-white text-sm font-medium text-[#6b7280]">
        <img
          src={LOGO_ISOTYPE}
          alt={`${COMPANY_NAME} isotipo`}
          className="h-14 w-14 rounded-md object-contain"
        />
        <span>Comprobando sesion...</span>
      </main>
    )
  }

  if (!session) {
    if (authPage === 'register') {
      return <Register onNavigate={setAuthPage} />
    }

    if (authPage === 'forgot-password') {
      return <ForgotPassword onNavigate={setAuthPage} />
    }

    return <Login onNavigate={setAuthPage} />
  }

  if (membership.loading) {
    return <main className="flex min-h-svh items-center justify-center text-sm text-[#6b7280]">Comprobando permisos...</main>
  }

  if (membership.status !== 'active') {
    return <AccessRestricted status={membership.status} />
  }

  if (membership.membership?.role === 'employee') {
    return <EmployeeArea user={user} onSignOut={handleSignOut} />
  }

  return (
    <>
      <AppLayout
        activePage={activePage}
        budgetSnapshot={budgetSnapshot}
        companySettings={companySettings}
        membership={membership.membership}
        onGeneratePdf={() => handleGeneratePdf()}
        onGenerateProfessionalPdf={() => handleGenerateProfessionalPdf()}
        onNavigate={handleNavigate}
        onSaveDraft={handleSaveDraft}
        onSignOut={handleSignOut}
        pdfStatus={pdfStatus}
        saveStatus={saveStatus}
      >
        {['module-personal', 'module-works', 'module-tenders', 'module-budgets', 'module-administration'].includes(activePage) ? (
          <ModuleHub moduleId={activePage} onNavigate={handleNavigate} canManageBusiness={['owner', 'admin'].includes(membership.role)} />
        ) : activePage === 'new-budget' ? (
          <NewBudget
            key={formKey}
            initialBudget={selectedBudget}
            initialBudgetNumber={getNextBudgetNumber(budgets)}
            defaultValues={selectedBudget ? {} : companySettings}
            dirtyStatus={
              saveStatus === 'saving'
                ? 'saving'
                : isBudgetDirty
                  ? 'dirty'
                  : saveStatus === 'saved'
                    ? 'saved'
                    : 'clean'
            }
            onBack={handleBackFromBudget}
            onBudgetChange={handleBudgetChange}
          />
        ) : activePage === 'settings' ? (
          <Settings
            onBack={() => setActivePage('dashboard')}
            onDataImported={handleDataImported}
            onSettingsSaved={handleSaveSettings}
            onShowToast={handleShowToast}
            settings={companySettings}
          />
        ) : activePage === 'workers' ? (
          <Workers membership={membership.membership} />
        ) : activePage === 'work-sessions' ? (
          <WorkSessions membership={membership.membership} />
        ) : activePage === 'incidents' ? (
          <Incidents />
        ) : activePage === 'documents' ? (
          <Documents membership={membership.membership} />
        ) : activePage === 'work-reports' ? (
          <WorkReports membership={membership.membership} />
        ) : activePage === 'monthly-control' ? (
          <MonthlyControl membership={membership.membership} />
        ) : activePage === 'labor-alerts' ? (
          <LaborAlerts />
        ) : activePage === 'tenders' ? (
          <Tenders membership={membership.membership} />
        ) : activePage === 'works' ? (
          <Works membership={membership.membership} />
        ) : activePage === 'time-tracking' ? (
          <EmployeeArea user={user} onSignOut={handleSignOut} onBackToOperations={() => handleNavigate('dashboard')} />
        ) : activePage === 'budgets' ? (
          <Dashboard
            budgets={budgets}
            loading={loading}
            onCreateBudget={handleCreateBudget}
            onDeleteBudget={handleDeleteBudget}
            onDuplicateBudget={handleDuplicateBudget}
            onGeneratePdf={handleGeneratePdf}
            onGenerateProfessionalPdf={handleGenerateProfessionalPdf}
            onOpenBudget={handleOpenBudget}
            onUpdateBudgetStatus={handleUpdateBudgetStatus}
            pdfGeneratingId={pdfGeneratingId}
          />
        ) : (
          <OperationsDashboard membership={membership.membership} userId={session?.user?.id} onNavigate={handleNavigate} />
        )}
      </AppLayout>
      <Toast message={toast?.message} type={toast?.type} />
      {pendingNavigation && (
        <ConfirmModal
          confirmLabel="Salir sin guardar"
          title="Cambios sin guardar"
          description="Este presupuesto tiene cambios sin guardar. Si vuelves al panel, perderas los cambios realizados desde el ultimo guardado."
          onCancel={() => setPendingNavigation(null)}
          onConfirm={handleConfirmNavigation}
        />
      )}
      {localMigrationSummary && (
        <LocalMigrationModal
          isCompleted={migrationStatus === 'completed'}
          isLoading={migrationStatus === 'loading'}
          onClearLocalCopy={handleClearLocalCopy}
          onImport={handleImportLocalData}
          onOmit={handleOmitLocalMigration}
          summary={localMigrationSummary}
        />
      )}
    </>
  )
}

export default App
