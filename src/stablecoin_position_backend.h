#pragma once

#include "logos_module_context.h"
#include "module_adapter.h"
#include "rep_stablecoin_position_source.h"

// Serves the screen. Reads only: it opens no wallet and submits nothing.
class StablecoinPositionBackend : public StablecoinPositionSimpleSource,
                                  public LogosModuleContext
{
public:
    QVariantMap readProtocol() override;
    QVariantMap readPosition(QString ownerId, QString feePerMillisecond,
                             QString redemptionRatePerMillisecond) override;
    QVariantMap walletAccounts() override;

private:
    QVariantMap describeFailure(ModuleAdapter& adapter, const QString& error);
};
